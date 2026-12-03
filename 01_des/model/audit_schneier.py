"""Read-only comparison with chapter 12 of Applied Cryptography, 2nd ed.

The reference PDF is a local audit input; it is not part of the project archive.
Requires pypdf for this audit only, not for RTL simulation or the DES model.
"""
from pathlib import Path
import json
import re
from pypdf import PdfReader

ROOT=Path(__file__).resolve().parent.parent
pdf=ROOT/'reference'/'schneier_applied_cryptography_2ed.pdf'
reader=PdfReader(pdf)
pages={i:reader.pages[i].extract_text() for i in range(378,387)}

def table(page,number,title,count):
    text=pages[page].split(f'Table {number}\n{title}\n',1)[1]
    data=re.match(r'[\d,\s]+',text)[0]
    values=list(map(int,re.findall(r'\d+',data)))
    assert len(values)==count,(number,len(values),count)
    return values

specs=[('IP',379,'12.1','Initial Permutation',64,64),
       ('PC1',380,'12.2','Key Permutation',56,64),
       ('PC2',381,'12.4','Compression Permutation',48,56),
       ('E',383,'12.5','Expansion Permutation',48,32),
       ('P',385,'12.7','P-Box Permutation',32,32),
       ('FP',386,'12.8','Final Permutation',64,64)]
model=json.loads((ROOT/'model'/'des_tables.json').read_text())
results=[]
for name,page,number,title,count,width in specs:
    expected=table(page,number,title,count)
    rtl=(ROOT/'rtl'/f'des_{name.lower()}.sv').read_text()
    actual=[width-int(x) for x in re.findall(r'i_data\[(\d+)\]',rtl)]
    assert actual==expected, f'RTL differs: {name}'
    assert model[name]==expected, f'Model differs: {name}'
    results.append({'block':name,'book_table':number,'pdf_page':page+1,'entries':count,'rtl':'MATCH','model':'MATCH'})

shifts=list(map(int,re.search(r'\nNumber ([\d ]+)\n',pages[381])[1].split()))
assert shifts==model['SHIFTS'] and len(shifts)==16
key_source=(ROOT/'rtl'/'key_scheduler.sv').read_text()
assert '((i == 0) || (i == 1) || (i == 8) || (i == 15)) ? 1 : 2' in key_source
assert shifts==[1 if i in (0,1,8,15) else 2 for i in range(16)]
results.append({'block':'key shifts','book_table':'12.3','pdf_page':382,'entries':16,'rtl':'MATCH','model':'MATCH'})

s_text=pages[383]+pages[384]
s_values=0
for box in range(1,9):
    match=re.search(rf'S-box {box}:\n(.*?)(?=S-box \d:|Previous Table of Contents)',s_text,re.S)
    entries=list(map(int,re.findall(r'\d+',match[1])))
    assert len(entries)==64,(box,len(entries))
    assert entries==[v for row in model['S'][box-1] for v in row]
    raw=list(map(lambda s:int(s,2),(ROOT/'rom'/f'sbox{box}.mem').read_text().split()))
    for address in range(64):
        row=((address>>5)<<1)|(address&1)
        col=(address>>1)&15
        assert raw[address]==entries[row*16+col],(box,address)
    assert raw==[int(x,2) for x in (ROOT/'quartus'/'rom'/f'sbox{box}.mem').read_text().split()]
    s_values+=64
    results.append({'block':f'S{box}','book_table':'12.6','pdf_pages':[384,385] if box<=2 else [385],'entries':64,'rom_raw_address':'MATCH','model':'MATCH'})

f_source=(ROOT/'rtl'/'f_function.sv').read_text()
qsf=(ROOT/'quartus'/'des_top.qsf').read_text()
for i in range(1,9):
    wrapper=(ROOT/'rtl'/f'sbox{i}_rom.sv').read_text()
    assert f'module sbox{i}_rom(' in wrapper
    assert f'rom/sbox{i}.mem' in wrapper
    assert f'$readmemb("rom/sbox{i}.mem", rom)' in wrapper
    assert 'logic [3:0] rom [0:63]' in wrapper
    assert f'sbox{i}_rom u_s{i}' in f_source
    assert f'sbox{i}_rom.sv' in qsf
    assert f'i_addr(xored[{47-6*(i-1)} -: 6])' in f_source
    assert f'o_data(s_concat[{31-4*(i-1)} -: 4])' in f_source

core=(ROOT/'rtl'/'des_core.sv').read_text()
round_source=(ROOT/'rtl'/'des_round.sv').read_text()
assert '.i_data({r[16],l[16]})' in core
assert '.i_data(r2), .o_data(L_out)' in round_source
assert '.i_data(l2 ^ f_res), .o_data(R_out)' in round_source
assert 'i < 16' in core

result={'book':'Bruce Schneier, Applied Cryptography, Second Edition, 1996',
        'isbn':'0471128457','chapter':'12.2 Description of DES',
        'book_url':'https://vpb.smallyu.net/%5BType%5D%20books/Applied%20Cryptography%20-%20B%20Schneier.pdf',
        'total_entries_checked':312+16+s_values,'differences':0,'tables':results,
        'sbox_implementation':'8 standalone ROM modules, each declaring its own 64 x 4 array and a literal readmemb filename; 128 instances after 16-round elaboration',
        'final_swap_and_feistel':'MATCH',
        'quartus_physical_rom_mapping':'not yet compiled in Quartus',
        'modelsim_required_by_lab':'not yet run in ModelSim'}
(ROOT/'docs'/'schneier_audit.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'tables_and_shifts':8,'values':result['total_entries_checked'],'differences':0,'sbox_files':8,'rom_files':8,'feistel':'MATCH'},ensure_ascii=False))
