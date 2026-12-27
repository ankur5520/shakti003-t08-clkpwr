# Supplement to the existing Makefile: make -f banner.mk banner-build CROSS=riscv-none-elf-
include Makefile
BANNER_DELAY_LOOPS ?= 300000
BANNER_CFLAGS = -march=rv32i -mabi=ilp32 -Os -ffreestanding -fno-builtin -fno-pic -fno-stack-protector -fno-jump-tables -msmall-data-limit=0 -mno-relax -mno-save-restore -Wall -Wextra -Werror
.PHONY: banner-firmware banner-build banner-sim banner-mapped banner-use-prebuilt restore-led
banner-firmware:
	$(PYTHON) scripts/generate_banner_text.py
	@mkdir -p build backup_before_banner
	@test -f backup_before_banner/boot.mem || cp boot.mem backup_before_banner/boot.mem
	@test -f backup_before_banner/code.mem || cp code.mem backup_before_banner/code.mem
	$(CROSS)gcc $(BANNER_CFLAGS) -DBANNER_DELAY_LOOPS=$(BANNER_DELAY_LOOPS) -nostdlib -nostartfiles -Wl,--no-relax -Wl,--build-id=none -Wl,-T,firmware/linker.ld -Wl,-Map,build/shakti_banner.map firmware/banner_start.S firmware/shakti_banner.c -o build/shakti_banner.elf
	$(PYTHON) scripts/check_banner_elf.py build/shakti_banner.elf
	$(CROSS)size build/shakti_banner.elf
	$(CROSS)objdump -d build/shakti_banner.elf > build/shakti_banner.dis
	$(PYTHON) scripts/elf_to_mem.py build/shakti_banner.elf
banner-build: banner-firmware
	$(MAKE) build
banner-sim: banner-firmware
	$(IVERILOG) $(SIM_FLAGS) -I tests -s tb_c_banner -o build/tb_c_banner $(ICE40_MODELS) $(filter-out rtl/vsd_shakti_top.v,$(SRCS)) tests/tb_c_banner.v
	$(VVP) build/tb_c_banner
# Only UART timing is accelerated in this mapped test; the C image is unchanged.
banner-mapped: banner-firmware
	$(YOSYS) -l build/banner_test_synth.log -p 'read_verilog -defer $(SRCS); chparam -set CLK_HZ 12000000 -set BAUD 1000000 $(TOP); synth_ice40 -device u -dsp -top $(TOP); check -assert; setundef -zero -params; write_verilog -noattr build/banner_test_mapped.v'
	$(IVERILOG) $(SIM_FLAGS) -I tests -s tb_c_banner_mapped -o build/tb_c_banner_mapped $(ICE40_MODELS) build/banner_test_mapped.v tests/tb_c_banner_mapped.v
	$(VVP) build/tb_c_banner_mapped
banner-use-prebuilt:
	@mkdir -p backup_before_banner
	@test -f backup_before_banner/boot.mem || cp boot.mem backup_before_banner/boot.mem
	@test -f backup_before_banner/code.mem || cp code.mem backup_before_banner/code.mem
	cp prebuilt/banner/boot.mem boot.mem
	cp prebuilt/banner/code.mem code.mem
	$(MAKE) build
restore-led:
	@test -f backup_before_banner/boot.mem && test -f backup_before_banner/code.mem || { echo 'No saved LED images'; exit 1; }
	cp backup_before_banner/boot.mem boot.mem
	cp backup_before_banner/code.mem code.mem
	$(MAKE) build
