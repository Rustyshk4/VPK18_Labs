from pathlib import Path
import pyslang
root=Path(__file__).resolve().parents[1]
comp=pyslang.ast.Compilation()
for f in (root/'rtl/files.f').read_text().splitlines()+['tb/tb_des_avalon.sv','tb/tb_des_avalon_demo.sv']:
 text='`timescale 1ns/1ps\n'+(root/f).read_text(encoding='utf-8-sig')
 text=text.replace('`include "avalon_bfm.svh"',(root/'tb/avalon_bfm.svh').read_text(encoding='utf-8'))
 comp.addSyntaxTree(pyslang.syntax.SyntaxTree.fromText(text,str(root/f)))
comp.getRoot()
diags=comp.getAllDiagnostics()
print(pyslang.DiagnosticEngine.reportAll(comp.sourceManager,diags))
errors=sum(d.isError() for d in diags)
print('Diagnostics',len(diags),'Errors',errors)
raise SystemExit(1 if errors else 0)
