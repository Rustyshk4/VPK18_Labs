"""Elaborate SystemRDL, check the register-map contract, compile SV with slang."""
from pathlib import Path
import json
import sys
import importlib.metadata
from systemrdl import RDLCompiler
from systemrdl.node import RegNode
from systemrdl.rdltypes import AccessType, OnWriteType
import pyslang
from pyslang import ast, syntax
root=Path(__file__).resolve().parents[1]
c=RDLCompiler();c.compile_file(str(root/'rdl/des_regs.rdl'),incl_search_paths=[str(root/'rdl')])
top=c.elaborate().top
children={n.inst_name:n for n in top.get_child_by_name('REGS').children()}
children['data_ram']=top.get_child_by_name('data_ram')
addresses={'version':0x00,'reset_control':0x04,'start_command':0x08,'status':0x0C,
'error_flags':0x10,'irq_enable':0x14,'key_lo':0x18,'key_hi':0x1C,
'block_count':0x20,'result_lo':0x24,'result_hi':0x28,'capacity':0x2C,'data_ram':0x1000}
assert {n:nod.absolute_address for n,nod in children.items()}==addresses
assert children['version'].get_child_by_name('major').get_property('reset')==1
assert children['start_command'].get_child_by_name('start_req').get_property('singlepulse')
for field in children['error_flags'].fields():
    assert field.get_property('onwrite')==OnWriteType.woclr
    assert field.get_property('hwset') and field.get_property('hwclr')
for reg in ['key_lo','key_hi','block_count']:
    assert children[reg].get_child_by_name('value').get_property('swwel').get_path()=='des_regs.REGS.status.busy'
for reg in ['result_lo','result_hi','data_ram']: assert children[reg].external
assert children['data_ram'].get_property('memwidth')==64
assert children['data_ram'].get_property('mementries')==256
fields={name:[{'name':f.inst_name,'low':f.low,'high':f.high,'sw':f.get_property('sw').name,
              'hw':f.get_property('hw').name} for f in node.fields()]
        for name,node in children.items() if isinstance(node,RegNode)}
sm=pyslang.SourceManager();opts=ast.CompilationOptions()
opts.defaultTimeScale=pyslang.TimeScale.fromString('1ns/1ps')
bag=pyslang.Bag();bag.compilationOptions=opts
compilation=ast.Compilation(bag)
for f in ['rtl/avalon_mm_intf.sv','generated/des_regs_pkg.sv','generated/des_regs.sv','rtl/des_regmap_wrapper.sv','tb/tb_des_regs.sv']:
    compilation.addSyntaxTree(syntax.SyntaxTree.fromFile(str(root/f),sm))
diagnostics=compilation.getAllDiagnostics()
messages=pyslang.DiagnosticEngine.reportAll(sm,diagnostics)
if messages: print(messages)
errors=sum(d.isError() for d in diagnostics)
assert errors==0, messages
report={'rdl_elaboration':'PASS','map_contract':'PASS','sv_elaboration_slang':'PASS',
        'sv_diagnostics':len(diagnostics),'modelsim_simulation':'NOT RUN HERE',
        'quartus_9_1':'NOT RUN HERE','iverilog':'Unsupported unpacked structs; not used for this block',
        'integration':'Instructor-style wrapper included; not connected to DES core yet','mem_depth':256,
        'register_addresses':{k:hex(v) for k,v in addresses.items()},'fields':fields,
        'tools':{p:importlib.metadata.version(p) for p in ['peakrdl-cli','peakrdl-regblock','peakrdl-html','systemrdl-compiler','pyslang']}}
(root/'docs/validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('PASS: SystemRDL elaboration, address/field contract, generated SV and testbench compilation (slang)')
print('Simulation in ModelSim and synthesis in Quartus are still required.')
