from pathlib import Path
from des_reference import encrypt
root=Path(__file__).resolve().parents[1]
blocks=[0x0123456789ABCDEF,0,0xFFFFFFFFFFFFFFFF]
keys=[0x133457799BBCDFF1,0]
(root/'tb/packet_expected.mem').write_text(''.join(f'{encrypt(b,k):016X}\n' for k in keys for b in blocks),encoding='ascii')
print('Generated six packet results from independent Python DES model')
