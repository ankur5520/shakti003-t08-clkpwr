#!/usr/bin/env python3
"""Directed plus deterministic random RV32I/CSR/trap program and store oracle."""
from pathlib import Path
import random
ROOT=Path(__file__).resolve().parents[1]
BASE=0x1000
def sx(v,n=32):return v-(1<<n) if v&(1<<(n-1)) else v
def main():
    ops=[];labels={};expected=[];regs=[0]*32;rng=random.Random(1847)
    def label(s):labels[s]=BASE+4*len(ops)
    def emit(word,text=''):ops.append((word,text))
    def li(rd,val):
        val&=0xffffffff;hi=(val+0x800)>>12;lo=sx((val-(hi<<12))&0xffffffff)
        emit(((hi&0xfffff)<<12)|(rd<<7)|0x37,f'lui x{rd}')
        emit(((lo&4095)<<20)|(rd<<15)|(rd<<7)|0x13,f'addi x{rd}')
        regs[rd]=val
    def save(rd,offset,value=None):
        emit(((offset>>5)<<25)|(rd<<20)|(31<<15)|(2<<12)|((offset&31)<<7)|0x23,f'sw x{rd}, {offset}(x31)')
        expected.append((0x80000000+offset,regs[rd] if value is None else value))
    def csr(rd,addr,rs,f3):emit((addr<<20)|(rs<<15)|(f3<<12)|(rd<<7)|0x73,f'csr {addr:x}')
    li(31,0x80000000)
    for rd in range(1,29):li(rd,rng.getrandbits(32))
    offset=0
    for n in range(96):
        rd=rng.randrange(1,29);aidx=rng.randrange(0,29);bidx=rng.randrange(0,29)
        a,b=regs[aidx],regs[bidx]
        kind=n%12;f7=0
        if kind==0:f3=0;v=a+b
        elif kind==1:f3=0;f7=32;v=a-b
        elif kind==2:f3=1;v=a<<(b&31)
        elif kind==3:f3=2;v=int(sx(a)<sx(b))
        elif kind==4:f3=3;v=int(a<b)
        elif kind==5:f3=4;v=a^b
        elif kind==6:f3=5;v=a>>(b&31)
        elif kind==7:f3=5;f7=32;v=sx(a)>>(b&31)
        elif kind==8:f3=6;v=a|b
        elif kind==9:f3=7;v=a&b
        else:
            imm=rng.randrange(-2048,2048);f3=0 if kind==10 else 7
            v=a+imm if f3==0 else a&(imm&0xffffffff)
            emit(((imm&4095)<<20)|(aidx<<15)|(f3<<12)|(rd<<7)|0x13,'op-imm')
            regs[rd]=v&0xffffffff;save(rd,offset);offset+=4;continue
        emit((f7<<25)|(bidx<<20)|(aidx<<15)|(f3<<12)|(rd<<7)|0x33,'op')
        regs[rd]=v&0xffffffff;save(rd,offset);offset+=4
    for off in [0,4,8,40,100]:
        val=next(v for a,v in expected if a==0x80000000+off)
        emit((off<<20)|(31<<15)|(2<<12)|(30<<7)|3,'lw x30')
        emit((1<<20)|(30<<15)|(30<<7)|0x13,'addi after load')
        save(30,offset,(val+1)&0xffffffff);offset+=4
    emit((123<<20)|0x13,'attempt write x0');save(0,offset,0);offset+=4
    pc=BASE+4*len(ops);emit((0x12345<<12)|(6<<7)|0x17,'auipc');save(6,offset,(pc+0x12345000)&0xffffffff);offset+=4
    # Taken branch and JAL must flush the deliberately unexpected stores.
    emit(('branch','branch_ok'),'beq zero,zero')
    emit((31<<15)|(2<<12)|0x23,'wrong-path store')
    label('branch_ok');pc=BASE+4*len(ops)
    emit(('jal',1,'jal_ok'),'jal x1')
    emit((31<<15)|(2<<12)|0x23,'wrong-path store')
    label('jal_ok');save(1,offset,pc+4);offset+=4
    csr(6,0x301,0,2);save(6,offset,0x40000100);offset+=4
    li(5,0x12345678);csr(0,0x340,5,1);csr(6,0x340,0,2);save(6,offset,0x12345678);offset+=4
    li(5,15);csr(0,0x340,5,2);csr(6,0x340,0,2);save(6,offset,0x1234567f);offset+=4
    li(5,0xf0);csr(0,0x340,5,3);csr(6,0x340,0,2);save(6,offset,0x1234560f);offset+=4
    emit(('lihi',5,'handler'));emit(('lilo',5,'handler'));csr(0,0x305,5,1)
    illegal_pc=BASE+4*len(ops)
    emit(0x02000033,'MUL must trap with MISA.M=0')
    # Handler stores precede the return signature at run time.
    expected.append((0x80000000+offset,2));cause_off=offset;offset+=4
    expected.append((0x80000000+offset,illegal_pc));mepc_off=offset;offset+=4
    li(5,0x600d600d);save(5,offset);offset+=4
    label('done');emit(('jal',0,'done'))
    label('handler')
    csr(6,0x342,0,2)
    emit(((cause_off>>5)<<25)|(6<<20)|(31<<15)|(2<<12)|((cause_off&31)<<7)|0x23)
    csr(7,0x341,0,2)
    emit(((mepc_off>>5)<<25)|(7<<20)|(31<<15)|(2<<12)|((mepc_off&31)<<7)|0x23)
    emit((4<<20)|(7<<15)|(7<<7)|0x13,'skip illegal instruction')
    csr(0,0x341,7,1);emit(0x30200073,'mret')
    words=[]
    for n,(word,*_) in enumerate(ops):
        pc=BASE+4*n
        if isinstance(word,tuple):
            name,*a=word
            if name=='branch':
                d=labels[a[0]]-pc;u=d&8191
                word=((u>>12)<<31)|(((u>>5)&63)<<25)|(((u>>1)&15)<<8)|(((u>>11)&1)<<7)|0x63
            elif name=='jal':
                rd,target=a;u=(labels[target]-pc)&0x1fffff
                word=((u>>20)<<31)|(((u>>1)&1023)<<21)|(((u>>11)&1)<<20)|(((u>>12)&255)<<12)|(rd<<7)|0x6f
            elif name=='lihi':
                rd,target=a;word=(((labels[target]+0x800)>>12)<<12)|(rd<<7)|0x37
            else:
                rd,target=a;lo=labels[target]-(((labels[target]+0x800)>>12)<<12)
                word=((lo&4095)<<20)|(rd<<15)|(rd<<7)|0x13
        words.append(word&0xffffffff)
    assert len(words)<1024
    (ROOT/'tests/rv32i_regression.mem').write_text(''.join(f'{w:08x}\n' for w in words+[0x13]*(1024-len(words))))
    (ROOT/'tests/rv32i_expected.mem').write_text(''.join(f'{a:08x}{v:08x}\n' for a,v in expected))
    (ROOT/'tests/regression_count.vh').write_text(f'localparam EXPECTED_STORES={len(expected)};\n')
    print(f'Generated {len(words)} instructions and {len(expected)} store expectations')
if __name__=='__main__':main()
