"""Instructor-style compiler/exporter API, adapted for DES and Avalon-MM."""
from pathlib import Path
import argparse
import re
from systemrdl import RDLCompiler, RDLCompileError
from peakrdl_regblock import RegblockExporter
from peakrdl_regblock.cpuif.avalon import Avalon_Cpuif
from peakrdl_regblock.udps import ALL_UDPS
from peakrdl_html import HTMLExporter

def format_generated_sv(source):
    """Apply the project's port names and two-space indentation to PeakRDL output."""
    names = {
        'clk': 'i_clk',
        'rst': 'i_rst',
        'avalon': 'io_avalon',
        'hwif_in': 'i_hwif',
        'hwif_out': 'o_hwif',
    }
    source = re.sub(r"\b(clk|rst|avalon|hwif_in|hwif_out)\b",
                    lambda match: names[match[0]], source)
    source = source.replace('input wire ', 'input logic ')
    return re.sub(r'(?m)^ +(?=\S)', lambda match: ' ' * (len(match[0]) // 2), source)


root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--mem-depth',type=int,default=256)
args=p.parse_args()
if not 1<=args.mem_depth<=7680: p.error('MEM_DEPTH must be 1..7680')
input_files=[root/'rdl/des_regs.rdl']
rdlc=RDLCompiler()
for udp in ALL_UDPS: rdlc.register_udp(udp)
try:
    for input_file in input_files:
        rdlc.compile_file(str(input_file),incl_search_paths=[str(root/'rdl')])
    design=rdlc.elaborate(top_def_name='des_regs',parameters={'MEM_DEPTH':args.mem_depth})
except RDLCompileError:
    raise SystemExit(1)
(root/'generated').mkdir(parents=True,exist_ok=True)
(root/'docs/html').mkdir(parents=True,exist_ok=True)
RegblockExporter().export(
    design,str(root/'generated'),cpuif_cls=Avalon_Cpuif,
    # The guide enables optional fan-in retiming. Keep it off here:
    # that template groups several readback registers in one always_ff,
    # contrary to the lab's one-register-per-always_ff requirement.
    retime_read_fanin=False,generate_hwif_report=True,
    default_reset_activelow=False,default_reset_async=False,
    reuse_hwif_typedefs=False,address_width=16,
)
for filename in ('des_regs.sv', 'des_regs_pkg.sv'):
    path = root / 'generated' / filename
    path.write_text(format_generated_sv(path.read_text(encoding='utf-8')),
                    encoding='utf-8', newline='\n')
HTMLExporter().export(design,str(root/'docs/html'),title='DES IP Register Map')
print('PASS: instructor-style API generation, 2 SV files, Avalon interface, HTML')

