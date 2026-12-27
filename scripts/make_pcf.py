#!/usr/bin/env python3
"""Clock pin is an explicit board assumption; references disagree (20/28/35)."""
import argparse
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--clock-pin',type=int,default=28);p.add_argument('--output',type=Path,default=Path('fpga/shakti_vsdsquadron.pcf'));a=p.parse_args()
pins={'clk':a.clock_pin,'reset_n':23,'uart_tx':4,'uart_rx':3,'led_green':39,'led_blue':40,'led_red':41}
if len(set(pins.values()))!=len(pins):raise SystemExit('Pin assignments collide')
if not all(1<=x<=48 for x in pins.values()):raise SystemExit('Expected SG48 physical pin numbers')
a.output.parent.mkdir(parents=True,exist_ok=True)
a.output.write_text('# TEMPORARY: verify the clock pad against your board revision.\n# Clock default 28 follows vsdip/vsdfpga_labs; alternatives seen: 20, 35.\n'+''.join(f'set_io {name:10s} {pin}\n' for name,pin in pins.items()))
print('Wrote',a.output,'clock pad',a.clock_pin)
