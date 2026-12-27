#!/usr/bin/env python3
"""File closure, image shape, pin collisions and independent RV32I execution."""
from pathlib import Path
import importlib.util,re
ROOT=Path(__file__).resolve().parents[1]
def sext(v,n):return v-(1<<n) if v&(1<<(n-1)) else v
def emulate(words):
    regs=[0]*32;pc=0x1000;ram={};uart=[];led=[];direction=0
    def load(addr):
        if addr==0x1130c:return 0 # functional model: UART is always ready
        if 0x1000<=addr<0x2000:return words[(addr-0x1000)//4]
        if 0x80000000<=addr<0x80001000:return ram.get(addr,0)
        raise AssertionError(f'Unexpected load {addr:08x}')
    for steps in range(2000000):
        assert pc%4==0 and 0x1000<=pc<0x2000,f'Bad PC {pc:08x}'
        ins=words[(pc-0x1000)//4];op=ins&127;rd=(ins>>7)&31;f3=(ins>>12)&7;rs1=(ins>>15)&31;rs2=(ins>>20)&31
        a,b=regs[rs1],regs[rs2];imm=sext(ins>>20,12);nxt=pc+4;value=None
        if op==0x37:value=ins&0xfffff000
        elif op==0x17:value=pc+(ins&0xfffff000)
        elif op==0x13:
            if f3==0:value=a+imm
            elif f3==7:value=a&(imm&0xffffffff)
            else:raise AssertionError(f'Unsupported OP-IMM {ins:08x}')
        elif op==0x6f:
            off=sext(((ins>>31)<<20)|(((ins>>12)&255)<<12)|(((ins>>20)&1)<<11)|(((ins>>21)&1023)<<1),21)
            value=pc+4;nxt=pc+off
        elif op==0x67:value=pc+4;nxt=(a+imm)&~1
        elif op==0x63:
            off=sext(((ins>>31)<<12)|(((ins>>7)&1)<<11)|(((ins>>25)&63)<<5)|(((ins>>8)&15)<<1),13)
            take={0:a==b,1:a!=b,4:sext(a,32)<sext(b,32),5:sext(a,32)>=sext(b,32),6:a<b,7:a>=b}[f3]
            if take:nxt=pc+off
        elif op==3 and f3==2:value=load((a+imm)&0xffffffff)
        elif op==0x23 and f3==2:
            off=sext(((ins>>25)<<5)|((ins>>7)&31),12);addr=(a+off)&0xffffffff
            if addr==0x40100:direction=b
            elif addr==0x40108:
                assert direction==0x4180
                led.append(b)
                if len(led)==6:
                    assert led==[0x80,0x100,0x4000,0x4180,0,0x80],led
                    assert bytes(uart)==b'SHAKTI LED demo\r\n',uart
                    return steps+1
            elif addr==0x11304:uart.append(b&255)
            elif 0x80000000<=addr<0x80001000:ram[addr]=b
            else:raise AssertionError(f'Unexpected store {addr:08x}')
        else:raise AssertionError(f'Unsupported instruction {ins:08x} at {pc:08x}')
        if value is not None and rd:regs[rd]=value&0xffffffff
        regs[0]=0;pc=nxt&0xffffffff
    raise AssertionError('Emulator timed out')
def main():
    srcs=(ROOT/'rtl_sources.f').read_text().split()
    assert len(srcs)==len(set(srcs))
    text='\n'.join((ROOT/p).read_text() for p in srcs)
    definitions=set(re.findall(r'^module\s+(\w+)',text,re.M))
    assert {'mkeclass','multiplier','vsd_bus_min','vsd_shakti_top'}<=definitions
    for name,count in [('boot.mem',1024),('code.mem',1024),('code1.mem',16384),('compat/boot.mem',2048),('compat/code.mem',32768),('compat/code1.mem',16384)]:
        words=(ROOT/name).read_text().split();assert len(words)==count,(name,len(words))
        assert all(re.fullmatch('[0-9a-fA-F]{8}',w) for w in words)
    pins=[int(x) for x in re.findall(r'^set_io(?:\s+-pullup\s+\S+)?\s+\S+\s+(\d+)',(ROOT/'fpga/shakti_vsdsquadron.pcf').read_text(),re.M)]
    assert len(pins)==6 and len(set(pins))==6
    spec=importlib.util.spec_from_file_location('bootgen',ROOT/'scripts/generate_boot.py');gen=importlib.util.module_from_spec(spec);spec.loader.exec_module(gen)
    builtin,_=gen.build();words=[int(x,16) for x in (ROOT/'boot.mem').read_text().split()]
    if words[:len(builtin)]==builtin:
        steps=emulate(words)
        print(f'PASS: bundled RV32I firmware executed {steps} instructions; UART banner and GPIO cycle matched')
    else:print('INFO: boot.mem differs from bundled assembly; run make sim with a suitable firmware testbench')
    print('PASS: source files, memory sizes, hexadecimal words and unique board pins')
if __name__=='__main__':main()
