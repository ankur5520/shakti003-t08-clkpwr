#!/usr/bin/env python3
"""Generate a deterministic RV32I LED/UART demo without a cross compiler.

The instruction encoder implements only the instructions used below. The
resulting listing is the authoritative source for the bundled boot.mem.
firmware/led_test.c is an equivalent C implementation, rebuilt separately.
"""
from pathlib import Path
import argparse

BASE=0x1000
REG={'zero':0,'ra':1,'sp':2,'t0':5,'t1':6,'t2':7,'s0':8,'s1':9,'a0':10,'t3':28,'t4':29}
def r(x): return REG[x] if isinstance(x,str) else x
def i_type(op,rd,f3,rs,imm):
    assert -2048<=imm<=2047
    return ((imm&4095)<<20)|(r(rs)<<15)|(f3<<12)|(r(rd)<<7)|op
def store(rs,base,imm):
    return (((imm>>5)&127)<<25)|(r(rs)<<20)|(r(base)<<15)|(2<<12)|((imm&31)<<7)|0x23
def branch(f3,rs1,rs2,off):
    assert off%2==0 and -4096<=off<4096
    u=off&8191
    return ((u>>12)<<31)|(((u>>5)&63)<<25)|(r(rs2)<<20)|(r(rs1)<<15)|(f3<<12)|(((u>>1)&15)<<8)|(((u>>11)&1)<<7)|0x63
def jal(rd,off):
    assert off%2==0 and -(1<<20)<=off<(1<<20)
    u=off&0x1fffff
    return ((u>>20)<<31)|(((u>>1)&1023)<<21)|(((u>>11)&1)<<20)|(((u>>12)&255)<<12)|(r(rd)<<7)|0x6f
def build():
    ops=[]; labels={}
    def label(name):labels[name]=BASE+4*len(ops)
    def emit(name,*args):ops.append((name,args))
    def li(rd,value):
        value&=0xffffffff
        hi=(value+0x800)>>12
        lo=value-((hi&0xfffff)<<12)
        if lo>0x7fffffff:lo-=1<<32
        if hi&0xfffff:emit('lui',rd,hi&0xfffff);emit('addi',rd,rd,lo)
        else:emit('addi',rd,'zero',lo)
    label('_start')
    li('sp',0x80001000);li('s0',0x40100);li('s1',0x11300)
    li('t1',0x4180);emit('sw','t1','s0',0)
    for ch in b'SHAKTI LED demo\r\n':
        li('a0',ch);emit('jal','ra','putchar')
    label('again')
    for bits in [0x80,0x100,0x4000,0x4180,0]:
        li('t1',bits);emit('sw','t1','s0',8);emit('jal','ra','delay')
    emit('jal','zero','again')
    label('putchar')
    emit('lw','t2','s1',12);emit('andi','t2','t2',2)
    emit('bne','t2','zero','putchar');emit('sw','a0','s1',4)
    emit('jalr','zero','ra',0)
    label('delay')
    li('t3',100000)
    label('delay_loop')
    emit('addi','t3','t3',-1);emit('bne','t3','zero','delay_loop')
    emit('jalr','zero','ra',0)
    words=[];listing=[]
    for n,(name,a) in enumerate(ops):
        pc=BASE+4*n
        if name=='lui':word=(a[1]<<12)|(r(a[0])<<7)|0x37
        elif name=='addi':word=i_type(0x13,a[0],0,a[1],a[2])
        elif name=='andi':word=i_type(0x13,a[0],7,a[1],a[2])
        elif name=='lw':word=i_type(3,a[0],2,a[1],a[2])
        elif name=='sw':word=store(*a)
        elif name=='bne':word=branch(1,a[0],a[1],labels[a[2]]-pc)
        elif name=='jal':word=jal(a[0],labels[a[1]]-pc)
        elif name=='jalr':word=i_type(0x67,a[0],0,a[1],a[2])
        else:raise ValueError(name)
        words.append(word&0xffffffff)
        for text,addr in labels.items():
            if addr==pc:listing.append(text+':')
        listing.append(f'{pc:08x}  {word:08x}  {name} '+', '.join(map(str,a)))
    return words,'\n'.join(listing)+'\n'
def write_words(path,words,count,fill=0):
    assert len(words)<=count
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(''.join(f'{x:08x}\n' for x in words+[fill]*(count-len(words))))
def main():
    p=argparse.ArgumentParser();p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);a=p.parse_args()
    words,listing=build()
    write_words(a.root/'boot.mem',words,1024,0x13)
    write_words(a.root/'code.mem',[],1024)
    # Unused by the minimal SoC, supplied for the original bank's file reference.
    write_words(a.root/'code1.mem',[],16384)
    write_words(a.root/'compat/boot.mem',words,2048,0x13)
    write_words(a.root/'compat/code.mem',[],32768)
    write_words(a.root/'compat/code1.mem',[],16384)
    (a.root/'firmware/boot_listing.txt').write_text(listing)
    print(f'Generated {len(words)} RV32I instructions at 0x1000; 4 KiB ROM / 4 KiB RAM')
if __name__=='__main__':main()
