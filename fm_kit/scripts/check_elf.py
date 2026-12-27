#!/usr/bin/env python3
"""Reject instructions this reduced SHAKTI profile cannot execute.

Unsupported: byte/halfword loads (lb, lbu, lh, lhu), M/A/C extensions.
"""
import re, subprocess, sys

BAD = re.compile(r'^(lb|lbu|lh|lhu|c\.\S+|mul\S*|div\S*|rem\S*|amo\S+|lr\.\S+|sc\.\S+)$')

def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: check_elf.py OBJDUMP ELF')
    objdump, elf = sys.argv[1:]
    dis = subprocess.run([objdump, '-d', '-M', 'no-aliases', elf], check=True, capture_output=True, text=True).stdout
    func, problems = '?', []
    for line in dis.splitlines():
        m = re.match(r'^[0-9a-f]+ <(.+)>:$', line)
        if m:
            func = m.group(1)
            continue
        m = re.match(r'^\s*([0-9a-f]+):\s+([0-9a-f]+)\s+(\S+)\s*(.*)$', line)
        if not m:
            continue
        addr, enc, op, args = m.groups()
        if len(enc) != 8 or BAD.match(op):
            problems.append(f'  0x{addr} in {func}: {op} {args}')
    if problems:
        print('ERROR: the program uses instructions this SHAKTI profile does not support:')
        print('\n'.join(problems[:20]))
        if len(problems) > 20:
            print(f'  ... and {len(problems) - 20} more')
        print('Byte/halfword loads usually come from reading char/uint8_t/uint16_t data.')
        print('Use rd8() from kit.h, or uint32_t arrays, instead.')
        sys.exit(1)
    print('ISA check passed (RV32I, word-only loads).')

if __name__ == '__main__':
    main()
