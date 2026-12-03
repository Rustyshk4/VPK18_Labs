import argparse
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'model'))
from des_reference import T, encrypt, permute

parser = argparse.ArgumentParser(description="Generate single-DES vectors or check ModelSim dumps.")
mode = parser.add_mutually_exclusive_group()
mode.add_argument("--check-rtl", action="store_true", help="Compare the three existing ModelSim dumps.")
mode.add_argument("--simulate", action="store_true", help="Generate vectors, run ModelSim in batch and check fresh dumps.")
args = parser.parse_args()

try:
    from cryptography.hazmat.decrepit.ciphers.algorithms import TripleDES
    from cryptography.hazmat.primitives.ciphers import Cipher, modes
except ImportError:
    parser.exit(1, 'Install the reference library with: python -m pip install "cryptography>=43"\n')

tb = root / 'tb'
key = 0x133457799BBCDFF1
input_path = tb / 'avalon_full_ram_input.mem'
words = input_path.read_text(encoding='ascii').splitlines()
if len(words) != 256 or any(not re.fullmatch(r'[0-9a-fA-F]{16}', word) for word in words):
    raise SystemExit(f'{input_path.name}: expected 256 lines of 16 HEX digits each')
full_ram_blocks = [int(word, 16) for word in words]

def ciphertexts(blocks, test_key):
    # Equal EDE keys cancel the two extra transformations, giving single DES.
    key_bytes = test_key.to_bytes(8, "big")
    encryptor = Cipher(TripleDES(key_bytes * 3), modes.ECB()).encryptor()
    ciphertext = encryptor.update(b"".join(block.to_bytes(8, "big") for block in blocks))
    ciphertext += encryptor.finalize()
    return [ciphertext[offset:offset + 8].hex() for offset in range(0, len(ciphertext), 8)]


expected = ciphertexts(full_ram_blocks, key)
dumps = {
    "full_ram_input_out.hex": [word.lower() for word in words],
    "full_ram_des_out.hex": expected,
    "full_ram_fifo_out.hex": expected,
}


def check_dumps(directory):
    for filename, reference in dumps.items():
        path = directory / filename
        if not path.is_file():
            parser.exit(1, f"Missing {path}. Run the full-RAM test in ModelSim first.\n")
        observed = path.read_text(encoding="ascii").lower().splitlines()
        if len(observed) != len(reference):
            parser.exit(1, f"{filename}: expected {len(reference)} words, got {len(observed)}.\n")
        for index, (actual, wanted) in enumerate(zip(observed, reference)):
            if actual != wanted:
                parser.exit(1, f"{filename}, block {index}: {actual} != {wanted}\n")
        print(f"PASS {filename}: {len(reference)} words")


if args.check_rtl:
    check_dumps(root / "sim")
    sys.exit(0)

first_ciphertext, rounds = encrypt(full_ram_blocks[0], key, trace=True)
if f"{first_ciphertext:016x}" != expected[0]:
    parser.exit(1, "The round-trace model disagrees with cryptography on block 0.\n")

(tb / 'avalon_full_ram_expected.mem').write_text(
    '\n'.join(expected) + '\n',
    encoding='ascii', newline='\n',
)
initial_state = permute(full_ram_blocks[0], 64, T['IP'])
(tb / 'avalon_full_ram_rounds.mem').write_text(
    f'{initial_state:028x}\n' + ''.join(f"{row['key']}{row['L']}{row['R']}\n" for row in rounds),
    encoding='ascii', newline='\n',
)

blocks = [
    0x0123456789ABCDEF, 0, 0xFFFFFFFFFFFFFFFF, 0x1122334455667788,
    0xFEDCBA9876543210, 0x8000000000000001, 0xA5A55A5AF00F0FF0, 0xDEADBEEFCAFEBABE,
]
(tb / 'avalon_expected.mem').write_text(
    '\n'.join(ciphertexts(blocks, key) + ciphertexts(blocks, 0)) + '\n',
    encoding='ascii',
)

if args.simulate:
    # Older ModelSim versions can fail when the working path contains Cyrillic.
    with tempfile.TemporaryDirectory(prefix="vpk18_sim_") as temp:
        work = Path(temp)
        for folder in ("rtl", "generated", "rom", "tb"):
            shutil.copytree(root / folder, work / folder)
        (work / "sim").mkdir()
        try:
            subprocess.run(["vlib", "work"], cwd=work, check=True)
            subprocess.run(
                ["vlog", "-sv", "+incdir+tb", "-f", "rtl/files.f", "tb/tb_des_avalon_full_ram.sv"],
                cwd=work, check=True,
            )
            result = subprocess.run(
                ["vsim", "-c", "-onfinish", "stop", "-do", "run 150000 ns; quit -f",
                 "work.tb_des_avalon_full_ram", "+batch"],
                cwd=work, check=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            )
        except (OSError, subprocess.CalledProcessError) as error:
            if isinstance(error, subprocess.CalledProcessError) and error.stdout:
                print(error.stdout.decode("ascii", errors="replace"))
            parser.exit(1, f"ModelSim failed: {error}\n")
        transcript = result.stdout.decode("ascii", errors="replace")
        print(transcript, end="")
        if "PASS tb_des_avalon_full_ram:" not in transcript:
            parser.exit(1, "The ModelSim full-RAM test did not report PASS.\n")
        check_dumps(work / "sim")
        for filename in dumps:
            shutil.copyfile(work / "sim" / filename, root / "sim" / filename)
