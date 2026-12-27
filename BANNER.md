# SHAKTI graphical ASCII logo, C banner and runtime sum demo

Your SHAKTI LED/UART program has run on the physical board. This addition uses
that SAME reduced CPU, internal 12 MHz HFOSC wrapper, reset pull-up, pin map and
115200 UART. It changes firmware only. No Bluespec or CPU Verilog changes.

The graphic is the original SHAKTI ASCII boot logo from IIT Madras boot.h,
not a replacement text heading. See firmware/shakti_logo.txt for the full
artwork and docs/shakti_ascii_preview.png for a rendered preview. The source
and GPL-3.0-or-later notice are preserved under reference/.

## Run from this repository

The graphical C source, word-packed text, compressed logo, clock/reset wrapper
and firmware images are already committed. Fresh clones use:

```sh
git clone https://github.com/vsdip/shakti_vsdfpga.git
cd shakti_vsdfpga
make
```

With the native tools and board/CH340 connected, this builds the committed
images, programs the FPGA and opens UART at 115200. There is no ZIP installer.
See README.md for one-time tools, wiring and the serial-port override.

To edit and recompile C with the Mac toolchain:

```sh
make banner CROSS=riscv-none-elf-
make
```

The firmware target backs up the previous boot.mem/code.mem when that backup
does not already exist. It generates the text header, compiles RV32I/ILP32,
checks the linked function instructions, converts ELF to memory images and
builds the FPGA bitstream. A compiler is optional for the default clone/run
flow because boot.mem/code.mem are committed.

The recorded C snapshot can also be used directly with:

```sh
make -f banner.mk banner-use-prebuilt
make
```

That target selects the snapshot images and rebuilds with your FPGA tools.

## Display

Use a monospaced terminal at least 60 columns by 40 rows. The C program clears
the terminal, draws the original SHAKTI ASCII logo, then prints:

```
=== SHAKTI - IIT MADRAS E-CLASS ===
RV32I | VSDSquadron FPGA Mini | UART 115200

Demo cycle: 1
Sum of 1 to 10:
1 + 2 + 3 + 4 + 5 + 6 + 7 + 8 + 9 + 10
RESULT = 55 (Hex: 0x37)
PASS: sum checked by SHAKTI
```

The complete display repeats after a software delay. Demo cycle wraps from
99 to 1 and is not a persistent boot counter. The LED is blue while calculating
and printing, green for PASS, or red for a failed sum. The delay is not a
calibrated two seconds. Rebuild with BANNER_DELAY_LOOPS=30000 to shorten it:

```sh
make banner BANNER_DELAY_LOOPS=30000
make
```

The initialized volatile upper bound keeps the sum calculation at runtime.
No printf, libc, interrupts, cycle counters, hardware multiply or divide is
required. Physical LED/UART and graphical-banner operation have been reported
working on the owner's Mac/board setup.

## Why strings are stored as words

The reduced bus supports aligned 32-bit memory reads. A conventional C char
string loop would usually use LBU, which is unsupported by this profile.
Text is therefore generated into aligned uint32_t arrays. uart_words performs
volatile word loads, then extracts characters in registers. Numeric formatting
uses subtraction and shifts. The small decimal formatter is limited to 0..99,
which covers every value printed by this demo. UART MMIO accesses are words.

The 827-byte CR/LF logo stream is stored as 172 bytes of run tokens plus a
32-byte character table. The C decoder reads only words. This keeps the larger
artwork within the device. No terminal image protocol or graphics library is
used; the output is ordinary ASCII. Edit the artwork in firmware/shakti_logo.txt
using its existing characters: space, left parenthesis, period, slash, comma
and asterisk. Newlines are converted to CR/LF by the generator.

Edit heading/body text in scripts/generate_banner_text.py. banner-firmware runs that script
automatically and regenerates firmware/banner_text.h and the UART test oracle.
Growing code or text can increase LUT use because this profile's ROM is logic.

## Validation

Tested here with bare-metal RISC-V GCC 12.2, Yosys 0.71, YoWASP nextpnr-ice40
and Icarus 11. Your GCC 15.2 may produce a different image and utilization.
The build runs an instruction checker on YOUR ELF and reports YOUR image size;
nextpnr reports YOUR fit/timing.

- Linked ELF: entry 0x1000; 1284 bytes text/constant data, 4 bytes initialized RAM
  and 4 bytes BSS; five linked functions, 214 32-bit instructions checked.
- No compressed, M, A or system instructions; memory loads/stores are LW/SW.
- RTL CPU simulation: all 1046 expected UART bytes, runtime result 55/0x37,
  initialized RAM startup and blue-to-green GPIO passed in 166294 cycles.
- Mapped CPU simulation: same C image, all 1046 bytes and PASS GPIO passed in
  167319 cycles including startup. Only the UART divider is accelerated to
  1 Mbaud for both simulations. The mapped test forces an ideal oscillator
  output because the vendor oscillator model is a black box.
- Actual 115200-baud FPGA build: 5083/5280 logic cells, 12/30 EBRs, one HFOSC,
  zero DSP; strict routing passed at 12 MHz, final estimated Fmax 14.09 MHz.
  Placement estimate was 12.60 MHz. Bitstream packing completed.

These automated tests check the first complete cycle. The owner subsequently
confirmed the graphical firmware on the physical board; the recorded tool
logs remain the original simulation/synthesis evidence. Logs and the tested ELF/disassembly/images/bitstream are included
under logs/banner and prebuilt/banner. The graphic uses most of the logic-cell
budget; native compiler/tool versions may change fit. If your build exceeds
capacity, use the supplied tested snapshot or banner-use-prebuilt target. The snapshot uses GCC 12.2; it does not
claim to be output from your Mac GCC 15.2.

Optional local simulations (require Icarus and Yosys models):

```sh
make -f banner.mk banner-sim CROSS=riscv-none-elf-
make -f banner.mk banner-mapped CROSS=riscv-none-elf-
```

The original make sim/sim-mapped smoke tests expect the LED firmware and should
be used after restoring it. To return to the saved working LED images:

```sh
make -f banner.mk restore-led
sudo "$(command -v iceprog)" build/vsd_shakti_top.bin
```

This firmware targets the committed internal-clock reduced SoC. It is not
firmware for the separate basicRISCV lab or the original full peripheral SoC.
