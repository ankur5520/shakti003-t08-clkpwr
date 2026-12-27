# SHAKTI E-class on the VSDSquadron FM kit — run your own C programs

A reduced SHAKTI E-class RISC-V core runs on the iCE40UP5K-SG48 of the
VSDSquadron FPGA Mini, with every peripheral on the VSDSquadron FM kit
reachable from C: 4 LEDs, RGB LED, buzzer, servo, 4 push buttons, 2 toggle
switches, 2-digit 7-segment display, PMOD pins and the OLED I2C pins.

The FPGA design is built **once**. After that, each C program is compiled
and patched into the bitstream in a few seconds (no synthesis), then flashed.

---

## Step 1 — Install the tools (once)

Works on **macOS** and **Ubuntu** (tested on 24.04). Pick your OS.

### macOS (Homebrew)

```sh
brew install yosys nextpnr-ice40 icestorm picocom python3
brew install icarus-verilog      # optional: only for `make sim`
```

You also need a RISC-V GCC. The Makefile expects `riscv-none-elf-gcc` on macOS
(the xPack toolchain); check it with `riscv-none-elf-gcc --version`.

### Ubuntu

```sh
sudo apt update
sudo apt install -y make python3 pipx fpga-icestorm picocom gcc-riscv64-unknown-elf
sudo apt install -y iverilog     # optional: only for `make sim`

# Current Yosys + nextpnr (the Ubuntu packages are too old, see below)
pipx install yowasp-yosys
pipx install yowasp-nextpnr-ice40
pipx ensurepath                  # then close and reopen the terminal
```

- `gcc-riscv64-unknown-elf` builds the 32-bit programs used here; the Makefile
  uses `riscv64-unknown-elf-gcc` automatically on Linux.
- `fpga-icestorm` provides `iceprog` for flashing.
- **Why pipx for Yosys/nextpnr:** with Ubuntu 24.04's `yosys` (0.33) and
  `nextpnr-ice40` (0.6) packages the design only reaches about 11.6 MHz and
  fails the 12 MHz timing check. The pipx `yowasp` builds are current releases
  (about 14 MHz). The Makefile picks them up automatically when they are installed.

Let your user access the USB programmer without `sudo` (once):

```sh
echo 'SUBSYSTEM=="usb", ATTRS{idVendor}=="0403", MODE="0666"' | sudo tee /etc/udev/rules.d/53-fpga-ftdi.rules
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG dialout $USER   # only needed for the UART terminal; log out and in again
```

Unplug and replug the board afterwards.

### Both: check everything is found

```sh
make check-tools
```

If your compiler has a different prefix, add it to every `make` command, for
example `CROSS=riscv32-unknown-elf-`.

## Step 2 — (Optional) Wire the UART adapter (CH340 / any 3.3 V USB-UART)

Skip this step if you don't need text output on your computer. Programs run the same
without it: anything sent to the UART is simply discarded. Without it, use only
`make flash` (not `make terminal` or `make run`) and watch the LEDs, 7-segment
display and buzzer instead.

| From | To |
| --- | --- |
| FPGA board USB-C | computer (programming + power) |
| CH340 USB | computer (serial terminal) |
| **PMOD pin 1 (FPGA pin 38)** | CH340 **RXD** |
| PMOD GND | CH340 GND |

Leave the CH340's 3.3 V/5 V pins unconnected. UART is 115200 8N1, transmit only.
(The original repo used FPGA pin 4; on the FM kit pin 4 is toggle switch 0, so
UART moved to the PMOD header.)

## Step 3 — Build the FPGA design (once, about 2 minutes)

```sh
cd shakti_vsdfpga_fmkit
make hardware
```

It ends with `Max frequency ... PASS at 12.00 MHz` and
`=== FPGA design ready ===`. You only repeat this if you change the Verilog.

## Step 4 — Run the demo program

```sh
make flash APP=firmware/main.c
make terminal                     # only if the UART adapter is wired; exit: Ctrl+A, then Ctrl+X
```

If several serial ports exist, choose one: `make terminal PICO_DEVICE=/dev/cu.usbserial-XXXX`
on macOS (`ls /dev/cu.*`) or `PICO_DEVICE=/dev/ttyUSB0` on Ubuntu (`ls /dev/ttyUSB*`).

What `firmware/main.c` does:
- LEDs count in binary; the 7-segment shows the same count (00–99)
- SW0 / SW1 / SW2 light the RGB LED red / green / blue, SW3 resets the count
- Toggle 0 ON: a beep on each count. Toggle 1 ON: the servo sweeps
- With the UART adapter wired, the terminal prints `count=… buttons=… toggles=…`

More examples:

```sh
make flash APP=firmware/examples/blink.c
make flash APP=firmware/examples/buttons.c
make flash APP=firmware/examples/sevenseg.c
make flash APP=firmware/examples/shakti_banner.c
make flash APP=firmware/examples/oled.c        # 128x32 OLED, small text
make flash APP=firmware/examples/oled_big.c    # 128x32 OLED, double-size text
```

## Step 5 — Write your own program

```sh
mkdir -p myapps
cat > myapps/hello.c <<'EOF'
#include "kit.h"

int main(void) {
    uart_puts("Hello from SHAKTI!\n");
    for (;;) {
        if (buttons() & SW0) { led_on(LED0); rgb_set(0, 1, 0); }
        else                 { led_off(LED0); rgb_set(0, 0, 0); }
        if (toggles() & 1u) buzzer_tone(1000, 50);
    }
}
EOF
make flash APP=myapps/hello.c
```

Programs with several C files: `make flash APP=myapps/main.c EXTRA_SRCS="myapps/oled.c myapps/util.c"`.

`make run APP=…` flashes and then opens the terminal in one step.
The program stays in the board's flash and runs again at every power-up.

## The C API (`firmware/kit.h`)

| Peripheral | Functions / registers |
| --- | --- |
| UART | `uart_putc(c)`, `uart_puts("text\n")`, `uart_putdec(n)`, `uart_puthex(n)` |
| Time | `delay_ms(ms)`, `delay_us(us)`, `ticks()` (12 MHz counter) |
| LEDs | `leds_write(mask)`, `led_on(LED0\|LED2)`, `led_off(...)` — 1 = on |
| RGB | `rgb_set(r, g, b)` |
| Buzzer (passive) | `buzzer_tone(freq_hz, ms)` |
| Servo | `servo_frame(pulse_us)` — one 20 ms frame; repeat to hold position |
| Buttons / toggles | `buttons()` → `SW0..SW3`, `toggles()` → bit 0/1 |
| 7-segment | `seg_show(value_0_99, ms)` or write `KIT_SEG` directly |
| PMOD / OLED pins | `gpio_output(PMOD2)`, `gpio_write(PMOD2, 1)`, `gpio_input(...)`, `gpio_read()` |

Pins configured as inputs have internal pull-ups, so I2C can be bit-banged
on `OLED_SCL`/`OLED_SDA` (`gpio_output` + `gpio_write(..., 0)` to pull low,
`gpio_input` to release). The full register map is in
[docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md).

### Rules for this CPU profile

- **8 KiB RAM** for code + data + stack (at least 1 KiB is kept for the stack).
- **RV32I only.** `*`, `/` and `%` work through libgcc but are slow.
- **No byte/halfword reads from memory.** Reading `char`/`uint8_t`/`uint16_t`
  data generates `lbu`/`lh`, which this bus does not support. Use `rd8(ptr)`
  for bytes and `uint32_t` arrays for tables. `uart_puts` already does this.
  `make flash` stops with a clear error that names the function if your
  program contains such an instruction. Byte writes are fine.
- No `printf`, no interrupts, no UART receive.

## Optional — simulate without the board

```sh
make sim APP=tests/sim_test.c     # self-checking: ends with "[tb] PASS"
make sim APP=myapps/hello.c SIM_CYCLES=200000
```

The UART is sped up in simulation and its output is printed to the console.
Button inputs are fixed in `tests/tb_kit.v`.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `iceprog` prints `Read error` / `ABORT` while verifying | Use slow SPI: `make flash APP=… ICEPROG="iceprog -s"`. Plug the board in directly, not through a hub. |
| `Library not loaded: libftdi1.2.dylib` (macOS) | `brew reinstall libftdi icestorm` |
| `Can't find iCE FTDI USB device` or `Permission denied` (Ubuntu) | Add the udev rule from Step 1 and replug, or add `SUDO=sudo` |
| `Permission denied` on the serial port (Ubuntu) | `sudo usermod -aG dialout $USER`, then log out and in |
| `Max frequency ... FAIL at 12.00 MHz` | Old Yosys/nextpnr: on Ubuntu install the pipx tools from Step 1 |
| `No USB serial port found` | Check the CH340 cable, then `ls /dev/cu.*` (macOS) or `ls /dev/ttyUSB*` (Ubuntu) and pass `PICO_DEVICE=` |
| Nothing in the terminal | Check CH340 RXD is on PMOD pin 1 (FPGA 38) with a shared GND |
| 7-segment digits swapped | Swap `SEG_DIG0`/`SEG_DIG1` in `kit.h` |

The original repository's notices and licences are kept in [reference/](reference/).
