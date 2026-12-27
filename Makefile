SHELL := /bin/bash
.DEFAULT_GOAL := run
TOP := vsd_shakti_top
YOSYS ?= yosys
NEXTPNR ?= nextpnr-ice40
ICEPACK ?= icepack
ICEPROG ?= iceprog
PYTHON ?= python3
HOST_OS := $(shell uname -s)
CROSS ?= $(if $(filter Darwin,$(HOST_OS)),riscv-none-elf-,riscv64-unknown-elf-)
SUDO ?= $(if $(filter Darwin,$(HOST_OS)),sudo,)
PICOCOM ?= picocom
CLOCK_PIN ?= 28
CLK_HZ ?= 12000000
FREQ_MHZ ?= 12
BAUD ?= 115200
PICO_DEVICE ?= auto
IVERILOG ?= iverilog
VVP ?= vvp
YOSYS_DATDIR ?= $(shell $(PYTHON) scripts/find_yosys_data.py)
ICE40_MODELS = $(YOSYS_DATDIR)/ice40/cells_sim.v
SIM_FLAGS = -g2012 -DNO_ICE40_DEFAULT_ASSIGNMENTS
PCF := fpga/shakti_vsdsquadron.pcf
SRCS := $(shell cat rtl_sources.f)

.PHONY: help images pins check-tools elaborate synth build flash firmware test sim sim-multiplier sim-bus sim-regfile sim-regression sim-mapped sim-mapped-regression terminal run check-board banner workflow-test clean
BOARD_ARGS = --port "$(PICO_DEVICE)" --baud "$(BAUD)" --iceprog "$(ICEPROG)" --picocom "$(PICOCOM)" --sudo "$(SUDO)" --bitstream build/$(TOP).bin
help:
	@echo 'make                    build committed firmware, program FPGA, and open UART'
	@echo 'make build              build the bitstream without accessing USB hardware'
	@echo 'make flash              build and program FPGA without opening UART'
	@echo 'make terminal           auto-detect the CH340 serial port and open UART'
	@echo 'make banner             recompile the graphical C demo and build the bitstream'
	@echo 'make test               check source closure, image shape and board pins'
	@echo 'make workflow-test      test USB-port selection and programming orchestration'
	@echo 'make sim                LED firmware smoke test; see BANNER.md for banner tests'
	@echo 'PICO_DEVICE=/dev/cu.YOUR_PORT selects a port when several adapters exist.'
	@echo 'Internal nominal 12 MHz HFOSC; leave reset pin 23 unconnected to run.'
check-board:
	$(PYTHON) scripts/board_io.py check $(BOARD_ARGS)
run:
	$(PYTHON) scripts/board_io.py check $(BOARD_ARGS)
	$(MAKE) build
	$(PYTHON) scripts/board_io.py run $(BOARD_ARGS)
banner:
	$(MAKE) -f banner.mk banner-build CROSS="$(CROSS)"
workflow-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_board_io.py' -v
images:
	$(PYTHON) scripts/generate_boot.py
pins:
	@echo 'This profile uses the included internal-clock PCF. Pin regeneration is disabled.'
check-tools:
	@command -v $(YOSYS) >/dev/null || { echo 'Missing yosys'; exit 1; }
	@command -v $(NEXTPNR) >/dev/null || { echo 'Missing nextpnr-ice40'; exit 1; }
	@command -v $(ICEPACK) >/dev/null || { echo 'Missing icepack'; exit 1; }
elaborate:
	@mkdir -p build
	$(YOSYS) -l build/elaborate.log -p 'read_verilog -lib +/ice40/cells_sim.v; read_verilog -defer $(SRCS); hierarchy -check -top $(TOP); proc; check -assert'
build: check-tools build/$(TOP).bin
synth: build/$(TOP).json
build/$(TOP).json: $(SRCS) rtl_sources.f boot.mem code.mem Makefile
	@mkdir -p build
	$(YOSYS) -l build/synth.log -p 'read_verilog -defer $(SRCS); chparam -set CLK_HZ $(CLK_HZ) -set BAUD $(BAUD) $(TOP); synth_ice40 -device u -dsp -top $(TOP); check -assert; stat; setundef -zero -params; write_json $@; write_verilog -noattr build/mapped.v'
build/$(TOP).asc: build/$(TOP).json $(PCF)
	$(NEXTPNR) --up5k --package sg48 --json $< --pcf $(PCF) --asc $@ --freq $(FREQ_MHZ) --log build/pnr.log
build/$(TOP).bin: build/$(TOP).asc
	$(ICEPACK) -s $< $@
flash: build
	$(PYTHON) scripts/board_io.py flash $(BOARD_ARGS)
firmware:
	@mkdir -p build
	$(CROSS)gcc -march=rv32i -mabi=ilp32 -Os -ffreestanding -fno-builtin -fno-pic -fno-stack-protector -msmall-data-limit=0 -nostdlib -nostartfiles -Wl,--no-relax -Wl,-T,firmware/linker.ld firmware/start.S firmware/led_test.c -o build/led_test.elf
	$(PYTHON) scripts/elf_to_mem.py build/led_test.elf
test:
	$(PYTHON) tests/check_package.py
sim: sim-multiplier sim-bus sim-regfile sim-regression
	@mkdir -p build
	$(IVERILOG) $(SIM_FLAGS) -s tb_soc -o build/tb_soc $(ICE40_MODELS) $(filter-out rtl/vsd_shakti_top.v,$(SRCS)) tests/tb_soc.v
	$(VVP) build/tb_soc
sim-multiplier:
	@mkdir -p build
	$(IVERILOG) -g2012 -s tb_multiplier -o build/tb_multiplier rtl/multiplier.v tests/tb_multiplier.v
	$(VVP) build/tb_multiplier
sim-bus:
	@mkdir -p build
	$(IVERILOG) -g2012 -s tb_bus -o build/tb_bus rtl/vsd_bus_min.v rtl/uart_tx_min.v tests/tb_bus.v
	$(VVP) build/tb_bus
sim-regfile:
	@mkdir -p build
	$(IVERILOG) $(SIM_FLAGS) -s tb_regfile -o build/tb_regfile $(ICE40_MODELS) rtl/vendor/RegFile.v tests/tb_regfile.v
	$(VVP) build/tb_regfile
sim-regression:
	@mkdir -p build
	$(PYTHON) tests/generate_cpu_regression.py
	$(IVERILOG) $(SIM_FLAGS) -I tests -s tb_cpu_regression -o build/tb_cpu_regression $(ICE40_MODELS) $(filter-out rtl/vsd_shakti_top.v,$(SRCS)) tests/tb_cpu_regression.v
	$(VVP) build/tb_cpu_regression
sim-mapped: build/$(TOP).json
	@test -f "$(YOSYS_DATDIR)/ice40/cells_sim.v" || { echo 'Set YOSYS_DATDIR to the Yosys share directory'; exit 1; }
	$(IVERILOG) $(SIM_FLAGS) -s tb_mapped_boot -o build/tb_mapped_boot $(YOSYS_DATDIR)/ice40/cells_sim.v build/mapped.v tests/tb_mapped_boot.v
	$(VVP) build/tb_mapped_boot
sim-mapped-regression:
	@mkdir -p build
	$(PYTHON) tests/generate_cpu_regression.py
	$(YOSYS) -l build/regression_synth.log -p 'read_verilog -defer $(SRCS); chparam -set ROM_FILE "tests/rv32i_regression.mem" $(TOP); synth_ice40 -device u -dsp -top $(TOP); check -assert; setundef -zero -params; write_verilog -noattr build/regression_mapped.v'
	$(IVERILOG) $(SIM_FLAGS) -I tests -s tb_mapped_regression -o build/tb_mapped_regression $(ICE40_MODELS) build/regression_mapped.v tests/tb_mapped_regression.v
	$(VVP) build/tb_mapped_regression
terminal:
	$(PYTHON) scripts/board_io.py terminal $(BOARD_ARGS)
clean:
	rm -rf build
