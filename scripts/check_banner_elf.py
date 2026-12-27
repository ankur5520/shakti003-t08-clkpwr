#!/usr/bin/env python3
"""Check linked function instructions against this reduced SoC's restrictions."""
import argparse,struct
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('elf',type=Path);a=p.parse_args()
data=a.elf.read_bytes()
if data[:7]!=b'\x7fELF\x01\x01\x01':raise SystemExit('Expected little-endian ELF32')
h=struct.unpack_from('<16sHHIIIIIHHHHHH',data)
if h[2]!=243 or h[4]!=0x1000 or h[7]&1:raise SystemExit('Expected non-compressed RISC-V entry at 0x1000')
sections=[struct.unpack_from('<IIIIIIIIII',data,h[6]+i*h[11]) for i in range(h[12])]
funcs=[]
for sec in sections:
 if sec[1]!=2:continue
 st=sections[sec[6]];strings=data[st[4]:st[4]+st[5]]
 for off in range(sec[4],sec[4]+sec[5],sec[9]):
  name,value,size,info,other,idx=struct.unpack_from('<IIIBBH',data,off)
  if info&15!=2 or not size or idx==0:continue
  end=strings.find(b'\0',name);label=strings[name:end].decode()
  target=sections[idx];blob=data[target[4]+value-target[3]:target[4]+value-target[3]+size]
  funcs.append((label,value,blob))
if not funcs:raise SystemExit('No function symbols found for instruction checking')
count=0
allowed={0x03,0x0f,0x13,0x17,0x23,0x33,0x37,0x63,0x67,0x6f}
for name,addr,blob in funcs:
 if addr%4 or len(blob)%4:raise SystemExit('Function not word aligned: '+name)
 for i in range(0,len(blob),4):
  w=int.from_bytes(blob[i:i+4],'little');op=w&127;f3=(w>>12)&7;f7=w>>25
  err=None
  if w&3!=3:err='compressed/non-32-bit instruction'
  elif op not in allowed:err='instruction outside this RV32I demo subset'
  elif op==0x03 and f3!=2:err='subword/non-word load'
  elif op==0x23 and f3!=2:err='subword/non-word store'
  elif op==0x33 and f7==1:err='M extension instruction'
  if err:raise SystemExit(f'{name}+0x{i:x} @0x{addr+i:x}: {w:08x}: {err}')
  count+=1
print(f'PASS: {len(funcs)} linked functions, {count} 32-bit instructions; word-only loads/stores and no M/A/C or system instructions')
