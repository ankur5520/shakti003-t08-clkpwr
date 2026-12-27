# SHAKTI E-class on the VSDSquadron FM kit.
#
#   make hardware                     build the FPGA design once (~2-5 min)
#   make flash APP=firmware/main.c    compile C, patch it into the bitstream, program
#   make terminal                     open the UART (115200 8N1)
#   make run   APP=...                flash + terminal
#   make sim   APP=...                simulate the C program on the RTL (no board)
SHELL := /bin/bash
.DEFAULT_GOAL := help
TOP      := vsd_shakti_top
HOST_OS  := $(shell uname -s)
CROSS    ?= $(if $(filter Darwin,$(HOST_OS)),riscv-none-elf-,riscv64-unknown-elf-)
# FPGA tools: the pip/pipx "yowasp" builds are used automatically when
# installed (current Yosys/nextpnr on any OS); otherwise the native tools.
YOWASP   := $(shell command -v yowasp-yosys >/dev/null 2>&1 && command -v yowasp-nextpnr-ice40 >/dev/null 2>&1 && echo yowasp-)
YOSYS    ?= $(YOWASP)yosys
NEXTPNR  ?= $(YOWASP)nextpnr-ice40
ICEPACK  ?= $(YOWASP)icepack
ICEBRAM  ?= $(YOWASP)icebram
ICEPROG  ?= iceprog
PICOCOM  ?= picocom
PYTHON   ?= python3
IVERILOG ?= iverilog
VVP      ?= vvp
SUDO     ?=
PICO_DEVICE ?= auto
BAUD     ?= 115200
CLK_HZ   ?= 12000000
FREQ_MHZ ?= 12

APP  ?= firmware/main.c
PCF  := fpga/shakti_vsdsquadron.pcf
SRCS := $(shell cat rtl_sources.f)
B    := build

CFLAGS  = -march=rv32i -mabi=ilp32 -Os -g -ffreestanding -fno-builtin -fno-pic \
          -fno-stack-protector -fno-jump-tables -fno-tree-loop-distribute-patterns \
          -ffunction-sections -fdata-sections -msmall-data-limit=0 -mno-relax \
          -Wall -Wextra -Ifirmware $(EXTRA_CFLAGS)
LDFLAGS = -nostdlib -nostartfiles -Wl,--no-relax -Wl,--build-id=none -Wl,--no-warn-rwx-segments \
          -Wl,--gc-sections -Wl,-T,firmware/linker.ld -Wl,-Map,$(B)/app.map
APP_SRCS = firmware/start.S firmware/runtime.c $(APP) $(EXTRA_SRCS)

# Never keep a half-written output (e.g. after a timing failure).
.DELETE_ON_ERROR:
.PHONY: help hardware app flash terminal run sim clean check-tools
help:
	@sed -n '2,8p' Makefile | sed 's/^# //'

check-tools:
	@for t in $(YOSYS) $(NEXTPNR) $(ICEPACK) $(ICEBRAM) $(ICEPROG) $(CROSS)gcc $(PYTHON); do \
	  command -v $$t >/dev/null || { echo "Missing tool: $$t"; exit 1; }; done
	@echo "All tools found. FPGA tools: $(YOSYS), $(NEXTPNR). Compiler: $(CROSS)gcc"

# ---- FPGA design (built once; independent of the C program) ----------------
# The RAM is synthesised with a random pattern so icebram can find and replace
# it with each compiled program later.
$(B)/seed.mem:
	@mkdir -p $(B)
	$(ICEBRAM) -g 32 2048 > $@

$(B)/$(TOP).json: $(SRCS) rtl_sources.f boot.mem $(B)/seed.mem
	$(YOSYS) -q -l $(B)/synth.log -p 'read_verilog -defer $(SRCS); chparam -set CLK_HZ $(CLK_HZ) -set BAUD $(BAUD) -set RAM_FILE "$(B)/seed.mem" $(TOP); synth_ice40 -device u -dsp -top $(TOP); check -assert; stat; write_json $@'

$(B)/base.asc: $(B)/$(TOP).json $(PCF)
	$(NEXTPNR) --up5k --package sg48 --json $< --pcf $(PCF) --asc $@ --freq $(FREQ_MHZ) --log $(B)/pnr.log -q
	@grep -E "ICESTORM_(LC|RAM):" $(B)/pnr.log | tail -2
	@grep -E "Max frequency for clock" $(B)/pnr.log | tail -1

hardware: $(B)/base.asc
	@echo "=== FPGA design ready. Now: make flash APP=firmware/main.c ==="

# ---- C program ------------------------------------------------------------
app:
	@mkdir -p $(B)
	$(CROSS)gcc $(CFLAGS) $(LDFLAGS) $(APP_SRCS) -o $(B)/app.elf -lgcc
	$(PYTHON) scripts/check_elf.py $(CROSS)objdump $(B)/app.elf
	$(CROSS)objdump -d $(B)/app.elf > $(B)/app.dis
	$(CROSS)size $(B)/app.elf
	$(PYTHON) scripts/elf_to_mem.py $(B)/app.elf -o $(B)/app.mem

# Patch the program into the pre-built design (no synthesis), then pack.
$(B)/app.bin: app $(B)/base.asc
	$(ICEBRAM) $(B)/seed.mem $(B)/app.mem < $(B)/base.asc > $(B)/app.asc
	$(ICEPACK) $(B)/app.asc $@

BOARD_ARGS = --port "$(PICO_DEVICE)" --baud "$(BAUD)" --iceprog "$(ICEPROG)" \
             --picocom "$(PICOCOM)" --sudo "$(SUDO)" --bitstream $(B)/app.bin
flash: $(B)/app.bin
	$(PYTHON) scripts/board_io.py flash $(BOARD_ARGS)

terminal:
	$(PYTHON) scripts/board_io.py terminal $(BOARD_ARGS)

run: $(B)/app.bin
	$(PYTHON) scripts/board_io.py run $(BOARD_ARGS)

# ---- Simulation (no board needed) -------------------------------------------
YOSYS_DATDIR ?= $(shell YOSYS=$(YOSYS) $(PYTHON) scripts/find_yosys_data.py)
SIM_CYCLES ?= 400000
sim: app
	$(IVERILOG) -g2012 -DNO_ICE40_DEFAULT_ASSIGNMENTS -o $(B)/tb_kit \
	  $(YOSYS_DATDIR)/ice40/cells_sim.v $(SRCS) tests/tb_kit.v
	$(VVP) $(B)/tb_kit +ram=$(B)/app.mem +cycles=$(SIM_CYCLES)

clean:
	rm -rf $(B)
