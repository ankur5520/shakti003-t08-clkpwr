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
| `rtl/vsd_soc_min.v`, `rtl/vsd_bus_min.v` | Replace full `mkSoc` and its fabric with a small AXI-Lite target, ROM/RAM, UART TX and RGB GPIO. |
| `rtl/vsd_shakti_top.v`, `rtl/reset_sync.v` | Nominal 12 MHz internal oscillator, synchronized reset/startup release and RGB driver. |

Original versions of the four edited vendor files are in `rtl/originals/`;
`verilog_reduction.patch` records the changes. Optional module source files
remain where needed for elaboration; constant-disabled paths allow synthesis
to remove unused hardware.

## Application loading

`make firmware` compiles `firmware/start.S` and `firmware/led_test.c` using
`firmware/linker.ld`. `scripts/elf_to_mem.py` converts ELF load segments to
`boot.mem` and `code.mem`. `make banner` compiles the graphical C example and
checks its linked function instructions.

`make` builds using the current memory images, programs the FPGA and opens
UART; it does not compile C automatically. Each application change requires
a bitstream rebuild and reflash. There is no UART program loader. Loading
software after configuring the FPGA would require additional loader and
UART RX support.

## Software contract

Build freestanding RV32I/ILP32 programs with the supplied startup and linker
script. This is a restricted demonstration profile, not a full ISA or
privileged-architecture compliance claim.

- Instructions and reads must be word aligned. Reads are 32-bit only;
  byte/halfword loads are unsupported. RAM byte write strobes are supported.
- C strings, standard string routines and normal `printf` can emit byte loads.
  The banner uses word-packed text and a small formatter instead. Inspect
  newly compiled applications for unsupported instructions and access widths.
- M/A/C instructions, user-mode state, debug, counters, interrupt delivery and
  delegation are disabled. Do not rely on timer interrupts or WFI wakeup.
  UART is TX only.
- The CSR backend retains `mstatus`, read-only `misa`, direct-mode `mtvec`,
  `mscratch`, `mepc`, `mcause`, `mtval`, trap entry and MRET. Other backend CSR
  reads return zero and writes are ignored; decoder legality is separate.

| Region / register | Address | Notes |
| --- | --- | --- |
| ROM | `0x00001000` | 4 KiB; `boot.mem`; LUT logic |
| RAM | `0x80000000` | 4 KiB; `code.mem`; eight EBRs |
| Initial stack top | `0x80001000` | Linker reserves at least 512 bytes for stack |
| GPIO direction | `0x00040100` | Bits 7/8/14: green/blue/red |
| GPIO output | `0x00040108` | Same RGB bits; input reads return zero |
| UART TX data | `0x00011304` | Send low byte using word MMIO |
| UART status | `0x0001130c` | Bit 1: busy; poll before sending |

## Selected build and validation

The selected build uses **5,199 / 5,280 logic cells (98.5%)**, **12 / 30 EBRs**,
one HFOSC and zero DSPs. The committed
[`logs/local_build/pnr.log`](../logs/local_build/pnr.log) passes 12 MHz with a
final post-route frequency estimate of 14.95 MHz. SPRAM is unused.
The ROM is logic, so application contents and compiler/tool versions can
change utilization and timing; 5,199 is a recorded build, not a fixed cost for
every application.

Targeted RTL and accelerated-UART mapped simulations checked the complete
ASCII output and sum result. CPU/CSR/trap regressions and USB orchestration
tests are also included. USB tests use mocks, and mapped tests use an ideal
oscillator; these do not measure physical USB behavior, oscillator tolerance
or silicon corners. The owner confirmed LED/UART and graphical banner
operation on their Mac and FPGA. Full compliance testing remains open.

Earlier snapshots remain under `logs/banner/` and `logs/internal_clock/`.
See [BANNER.md](../BANNER.md) and [VALIDATION.md](../VALIDATION.md) for their
original validation records.

## Attribution

Original SHAKTI sources and license references remain under
[`reference/`](../reference/) and in vendor file headers. The ASCII artwork is
from IIT Madras `boot.h`; its original notice and GPL-3.0-or-later license are
included. Retain these notices when redistributing the project.
