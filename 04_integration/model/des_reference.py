"""Independent, untimed DES model. Standard-library-only runtime.

With --generate, produce deterministic verification vectors. If cryptography is
installed, cross-check every vector with OpenSSL-backed TripleDES(K,K,K),
which is mathematically identical to single DES(K).
"""
from pathlib import Path
import argparse
import json
import random

HERE=Path(__file__).resolve().parent
T=json.loads((HERE/'des_tables.json').read_text(encoding='utf-8'))

def permute(value,width,table):
    result=0
    for bit in table:
        result=(result<<1)|((value>>(width-bit))&1)
    return result

def key_schedule(key):
    cd=permute(key,64,T['PC1']); c=cd>>28; d=cd&0xfffffff
    result=[]
    for n in T['SHIFTS']:
        c=((c<<n)|(c>>(28-n)))&0xfffffff
        d=((d<<n)|(d>>(28-n)))&0xfffffff
        result.append(permute((c<<28)|d,56,T['PC2']))
    return result

def f_function(r,k):
    x=permute(r,32,T['E'])^k
    s=0
    for i,box in enumerate(T['S']):
        b=(x>>(42-6*i))&63
        row=((b>>5)<<1)|(b&1); col=(b>>1)&15
        s=(s<<4)|box[row][col]
    return permute(s,32,T['P'])

def encrypt(block,key,trace=False):
    ip=permute(block,64,T['IP']); l=ip>>32; r=ip&0xffffffff
    states=[]
    for i,k in enumerate(key_schedule(key),1):
        f=f_function(r,k); l,r=r,l^f
        states.append({'round':i,'key':f'{k:012X}','f':f'{f:08X}','L':f'{l:08X}','R':f'{r:08X}'})
    cipher=permute((r<<32)|l,64,T['FP'])
    return (cipher,states) if trace else cipher

def generate():
    root=HERE.parent
    rng=random.Random(0xDE52026)
    keys=[0x133457799BBCDFF1,0,0xffffffffffffffff]+[rng.getrandbits(64) for _ in range(5)]
    vectors=[]
    for key in keys:
        blocks=[0x0123456789abcdef,0,0xffffffffffffffff]+[1<<i for i in range(64)]+[rng.getrandbits(64) for _ in range(61)]
        for block in blocks: vectors.append((key,block,encrypt(block,key)))
    assert len(vectors)==1024
    assert encrypt(0x0123456789abcdef,keys[0])==0x85e813540f0ab405
    assert encrypt(0,0)==0x8ca64de9c1b123a7
    assert encrypt(0xffffffffffffffff,0xffffffffffffffff)==0x7359b2163e4edc58
    external='not installed; known-answer checks only'
    try:
        from cryptography.hazmat.decrepit.ciphers.algorithms import TripleDES
        from cryptography.hazmat.primitives.ciphers import Cipher,modes
    except ImportError:
        pass
    else:
        for key in keys:
            subset=[v for v in vectors if v[0]==key]
            enc=Cipher(TripleDES(key.to_bytes(8,'big')*3),modes.ECB()).encryptor()
            plain=b''.join(p.to_bytes(8,'big') for _,p,_ in subset)
            actual=enc.update(plain)+enc.finalize()
            expect=b''.join(c.to_bytes(8,'big') for _,_,c in subset)
            assert actual==expect, f'OpenSSL mismatch for key {key:016X}'
        external='OpenSSL-backed cryptography TripleDES(K,K,K): 1024/1024 match'
    (root/'tb'/'vectors.txt').write_text(''.join(f'{k:016X} {p:016X} {c:016X}\n' for k,p,c in vectors),encoding='ascii')
    raw=[]
    for a in range(64):
        for box in T['S']: raw.append(box[((a>>5)<<1)|(a&1)][(a>>1)&15])
    # One 32-bit packed S1..S8 expected word per raw input address.
    (root/'tb'/'rom_expected.mem').write_text(''.join(''.join(f'{v:X}' for v in raw[a*8:a*8+8])+'\n' for a in range(64)),encoding='ascii')
    cipher,trace=encrypt(0x0123456789abcdef,keys[0],True)
    assert trace[0]['L']=='F0AAF0AA' and trace[0]['R']=='EF4A6544'
    # Independent demo expectations: one 112-bit {K_i,L_i,R_i} word per round.
    (root/'tb'/'demo_round_expected.mem').write_text(
        ''.join(s['key']+s['L']+s['R']+'\n' for s in trace),encoding='ascii')
    (root/'docs'/'example_trace.json').write_text(json.dumps({'plaintext':'0123456789ABCDEF','key':'133457799BBCDFF1','ciphertext':f'{cipher:016X}','rounds':trace},indent=2),encoding='ascii')
    report={'vectors':len(vectors),'keys':len(keys),'vectors_per_key':128,'external_check':external,'known_answers':3}
    (root/'docs'/'model_results.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps(report,ensure_ascii=False))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--generate',action='store_true');p.add_argument('--plaintext',default='0123456789ABCDEF');p.add_argument('--key',default='133457799BBCDFF1');p.add_argument('--trace',action='store_true');args=p.parse_args()
    if args.generate: generate()
    elif args.trace:
        c,states=encrypt(int(args.plaintext,16),int(args.key,16),True)
        print(json.dumps({'ciphertext':f'{c:016X}','rounds':states},indent=2))
    else: print(f'{encrypt(int(args.plaintext,16),int(args.key,16)):016X}')
