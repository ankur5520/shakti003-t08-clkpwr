# Implementation details

The two-step quick start is in the [README](../README.md).

## Architecture

![Original SHAKTI E-class and reduced VSDFPGA implementation](images/shakti_eclass_comparison.png)

The reduced CPU retains the SHAKTI three-stage pipeline, decoder, integer ALU,
forwarding and AXI-Lite adapter. Generated Verilog is built directly; no
Bluespec compiler or configuration change is required.

| File | Reduction |
| --- | --- |
| `rtl/vendor/RegFile.v` | Synchronous BRAM GPR file: two replicated CPU read banks, four EBRs; debug read ports return zero. |
| `rtl/vendor/mkstage1.v` | Add an operand-read wait for the synchronous register file. |
| `rtl/vendor/mkcsrfile.v` | Small machine-mode CSR backend; fixed MISA `0x40000100`. |
| `rtl/vendor/FIFO2.v` | Reduce depth from two entries to one, with conservative readiness and lower throughput. |
| `rtl/vsd_soc_min.v`, `rtl/vsd_bus_min.v` | Replace full `mkSoc` and its fabric with a small AXI-Lite target, ROM/RAM, UART TX, RGB and kit GPIO. |
| `rtl/vsd_shakti_top.v`, `rtl/reset_sync.v` | Nominal 12 MHz internal oscillator, synchronized reset/startup release and RGB driver. |

Original versions of the four edited vendor files are in `rtl/originals/`;
`verilog_reduction.patch` records the changes. Optional module source files
remain where needed for elaboration; constant-disabled paths allow synthesis
to remove unused hardware.

## FM-kit changes

| File | Change |
| --- | --- |
| `rtl/vsd_shakti_top.v` | Kit pin-out: 4 LEDs, buzzer, servo, 4 push buttons, 2 toggles, 2-digit 7-segment, 7 PMOD GPIO + OLED SCL/SDA (tristate with pull-ups). No reset pin (pin 23 is segment g); power-on reset only. UART TX moved to PMOD pin 1 (FPGA pin 38) because pin 4 is a toggle switch on the kit. |
| `rtl/vsd_bus_min.v` | ROM reduced to a fixed 16-word boot stub; RAM grown to 8 KiB (16 EBRs) and holds the whole program; new kit registers and a free-running cycle counter. |
| `fpga/shakti_vsdsquadron.pcf` | Pins from `VSDSquadronFM.pcf` in vsdip/VSDSquadron_FM_Kit. |

## Application loading

`boot.mem` (ROM at `0x00001000`) contains only `lui t0,0x80000; jalr x0,0(t0)`.
Applications are linked at `0x80000000` by `firmware/linker.ld` and placed in
RAM. The FPGA design is synthesised once with a random RAM pattern
(`build/seed.mem`); `make flash APP=...` compiles the C program, converts it
with `scripts/elf_to_mem.py`, and uses `icebram` to swap the pattern for the
program in the placed-and-routed design, so no synthesis is needed per program.

Because the program sits in RAM, `.data` is pre-loaded by the bitstream and
`start.S` only sets `sp`/`gp` and clears `.bss`. Programs therefore start fresh
only after the FPGA is (re)configured, which happens on every power-up.

## Software contract

- RV32I only (no M/A/C). Multiply/divide work through libgcc routines.
- Memory reads must be 32-bit words; `lb/lbu/lh/lhu` are unsupported.
  Byte and halfword writes to RAM are supported at any address (the core
  sends shifted strobes; the bus no longer rejects unaligned RAM writes). `scripts/check_elf.py` rejects
  unsupported instructions at build time. Use `rd8()` from `kit.h`.
- Interrupts, CSR counters, UART RX and debug are disabled. Use the `TIMER`
  register for time.

| Region / register | Address | Notes |
| --- | --- | --- |
| Boot ROM | `0x00001000` | 16 words, fixed |
| RAM | `0x80000000` | 8 KiB: code, data, bss, stack (stack top `0x80002000`) |
| UART TX data / status | `0x00011304` / `0x0001130c` | status bit 1 = busy |
| RGB enable / value | `0x00040100` / `0x00040108` | bits 7/8/14 = G/B/R |
| `KIT_OUT` | `0x00040200` | bits 0-3 LED0-3, 4 buzzer, 5 servo (1 = on) |
| `KIT_IN` | `0x00040204` | bits 0-3 push SW0-3, 4-5 toggles (1 = on) |
| `KIT_SEG` | `0x00040208` | bits 0-6 segments a-g, 7 dig0, 8 dig1 (1 = lit) |
| `GPIO_OE` / `GPIO_OUT` / `GPIO_IN` | `0x0004020c` / `0x00040210` / `0x00040214` | bits 0-6 PMOD2-8, 7 OLED SCL, 8 OLED SDA |
| `TIMER` | `0x00040218` | free-running 12 MHz cycle counter |

## Build results (this profile)

Yosys + nextpnr: **4,340 / 5,280 logic cells (82%)**, **20 / 30 EBRs**,
31 / 39 I/O, post-route about 14-15 MHz against the 12 MHz target. Utilisation
no longer depends on the C program. `make sim APP=tests/sim_test.c` runs a
self-checking program on the RTL and checks every kit pin level.
The internal oscillator is nominally 12 MHz with roughly +/-10 % tolerance, so
`delay_ms()` and buzzer tones are approximate.

## Attribution

Original SHAKTI sources and license references remain under
[`reference/`](../reference/) and in vendor file headers. The ASCII artwork is
from IIT Madras `boot.h`; its original notice and GPL-3.0-or-later license are
included. Retain these notices when redistributing the project.
