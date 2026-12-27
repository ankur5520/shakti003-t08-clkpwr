#!/usr/bin/env python3
"""Pack UART text as 32-bit words and write the first-cycle test oracle."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
TEXT={
 'clear':'\x1b[2J\x1b[H',
 'heading':'\r\n=== SHAKTI - IIT MADRAS E-CLASS ===\r\nRV32I | VSDSquadron FPGA Mini | UART 115200\r\n',
 'cycle':'\r\nDemo cycle: ',
 'sum':'\r\nSum of 1 to 10:\r\n',
 'result':'\r\nRESULT = ',
 'hex':' (Hex: 0x',
 'pass':')\r\nPASS: sum checked by SHAKTI\r\n',
 'fail':')\r\nFAIL: unexpected sum\r\n',
 'plus':' + ',
}
def main():
 header=['/* SPDX-License-Identifier: GPL-3.0-or-later */',
         '/* Generated text and compressed IIT Madras SHAKTI artwork. */']
 for name,s in TEXT.items():
  data=s.encode('ascii')+b'\0';data+=b'\0'*((-len(data))%4)
  words=[int.from_bytes(data[i:i+4],'little') for i in range(0,len(data),4)]
  header+=['static const uint32_t text_'+name+'[] = {','    '+','.join('0x%08xu'%w for w in words),'};']
 logo=(ROOT/'firmware/examples/shakti_logo.txt').read_text().replace('\n','\r\n')
 alphabet=' (./,*\r\n'
 runs=[]
 for char in logo:
  if runs and runs[-1][0]==char and runs[-1][1]<31:runs[-1][1]+=1
  else:runs.append([char,1])
 tokens=[(count<<3)|alphabet.index(char) for char,count in runs]+[0]
 tokens+=[0]*((-len(tokens))%4)
 packed=[sum(tokens[i+j]<<(8*j) for j in range(4)) for i in range(0,len(tokens),4)]
 header+=['static const uint32_t logo_alphabet[] = {',
          '    '+','.join(str(ord(c))+'u' for c in alphabet),'};',
          'static const uint32_t logo_runs[] = {',
          '    '+','.join('0x%08xu'%w for w in packed),'};']
 print('Logo: %d UART bytes compressed into %d data bytes'%(len(logo),len(packed)*4))
 (ROOT/'firmware/examples/banner_text.h').write_text('\n'.join(header)+'\n')
 expected=TEXT['clear']+logo+TEXT['heading']+TEXT['cycle']+'1'+TEXT['sum']+' + '.join(str(i) for i in range(1,11))+TEXT['result']+'55'+TEXT['hex']+'37'+TEXT['pass']
 raw=expected.encode('ascii')
 (ROOT/'tests/banner_expected.txt').write_bytes(raw)
 (ROOT/'tests/banner_expected.mem').write_text(''.join('%02x\n'%b for b in raw))
 (ROOT/'tests/banner_count.vh').write_text('localparam integer EXPECTED_BYTES=%d;\n'%len(raw))
 print('Generated packed UART text and %d expected bytes'%len(raw))
if __name__=='__main__':main()
