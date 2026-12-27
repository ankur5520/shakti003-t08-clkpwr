#!/usr/bin/env python3
"""Convert little-endian ELF32 PT_LOAD segments to demo ROM/RAM word images."""
import argparse,struct
from pathlib import Path
def main():
    p=argparse.ArgumentParser();p.add_argument('elf',type=Path);p.add_argument('--root',type=Path,default=Path('.'));a=p.parse_args()
    data=a.elf.read_bytes()
    if data[:7]!=b'\x7fELF\x01\x01\x01':raise SystemExit('Expected little-endian ELF32')
    hdr=struct.unpack_from('<16sHHIIIIIHHHHHH',data)
    if hdr[2]!=243:raise SystemExit('Expected RISC-V ELF machine type')
    if hdr[4]!=0x1000:raise SystemExit('Entry point must be 0x1000')
    rom=bytearray(b'\x13\x00\x00\x00'*1024);ram=bytearray(4096)
    for i in range(hdr[10]):
        typ,off,vaddr,paddr,size,memsize,flags,align=struct.unpack_from('<IIIIIIII',data,hdr[5]+i*hdr[9])
        if typ!=1 or size==0:continue
        if off+size>len(data):raise SystemExit('Truncated ELF segment')
        if 0x1000<=paddr and paddr+size<=0x2000:dst,base=rom,0x1000
        elif 0x80000000<=paddr and paddr+size<=0x80001000:dst,base=ram,0x80000000
        else:raise SystemExit(f'Load segment 0x{paddr:08x}+{size} exceeds the demo memory map')
        dst[paddr-base:paddr-base+size]=data[off:off+size]
    for name,blob in [('boot.mem',rom),('code.mem',ram)]:
        (a.root/name).write_text(''.join(f'{int.from_bytes(blob[i:i+4],"little"):08x}\n' for i in range(0,len(blob),4)))
    print('Wrote boot.mem and code.mem from ELF load addresses')
if __name__=='__main__':main()
