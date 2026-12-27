#!/usr/bin/env python3
"""Convert an RV32 ELF linked at 0x80000000 into a RAM image (2048 x 32-bit hex words)."""
import argparse, struct
from pathlib import Path

RAM_BASE, RAM_SIZE = 0x80000000, 8192

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('elf', type=Path)
    p.add_argument('-o', '--output', type=Path, default=Path('code.mem'))
    a = p.parse_args()
    data = a.elf.read_bytes()
    if data[:7] != b'\x7fELF\x01\x01\x01':
        raise SystemExit('Expected a little-endian ELF32 file')
    hdr = struct.unpack_from('<16sHHIIIIIHHHHHH', data)
    if hdr[2] != 243:
        raise SystemExit('Expected a RISC-V ELF')
    if hdr[4] != RAM_BASE:
        raise SystemExit(f'Entry point is 0x{hdr[4]:08x}; it must be 0x{RAM_BASE:08x} (use firmware/start.S and firmware/linker.ld)')
    ram = bytearray(RAM_SIZE)
    for i in range(hdr[10]):
        typ, off, vaddr, paddr, size, memsize, flags, align = struct.unpack_from('<IIIIIIII', data, hdr[5] + i * hdr[9])
        if typ != 1 or size == 0:
            continue
        if not (RAM_BASE <= paddr and paddr + size <= RAM_BASE + RAM_SIZE):
            raise SystemExit(f'Segment 0x{paddr:08x}+{size} does not fit in the 8 KiB RAM')
        ram[paddr - RAM_BASE:paddr - RAM_BASE + size] = data[off:off + size]
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(''.join(f'{int.from_bytes(ram[i:i+4], "little"):08x}\n' for i in range(0, RAM_SIZE, 4)))
    print(f'Wrote {a.output} ({RAM_SIZE // 4} words)')

if __name__ == '__main__':
    main()
