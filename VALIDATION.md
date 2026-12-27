# Internal-clock update validation

Yosys 0.71, nextpnr-ice40 0.11.1 YoWASP builds and Icarus 11 were used.
Physical board testing has not been performed here. This supersedes the previous
external-clock profile's timing and board-connection assumptions.

- Source/image checks: PASS (logs/internal_clock/package_check.txt).
- RTL multiplier/bus/GPR/CPU tests: PASS (logs/internal_clock/rtl_sim.txt).
- Synthesis and structural checks: PASS (logs/internal_clock/synth.log).
- Strict UP5K SG48 routing at 12 MHz: PASS; 4287 LCs, 12 EBRs, 1 HFOSC,
  zero DSPs; post-route estimate 15.28 MHz (logs/internal_clock/pnr.log).
- Mapped boot: PASS; full UART banner and first green LED in 19148 ideal cycles
  (logs/internal_clock/mapped_boot.txt).
- Mapped CPU/CSR/trap regression: PASS; 111 stores in 3037 ideal cycles
  (logs/internal_clock/mapped_regression.txt).
- icepack: PASS; prebuilt/shakti_internal_12MHz.bin generated from final ASC.

The HFOSC output is driven by the mapped testbench's ideal clock. Vendor HFOSC
and RGB driver simulation models are black boxes. These checks do not measure
the physical oscillator, pad pull-ups, real serial timing or board behavior.
See README.md for firmware restrictions and Mac testing instructions.
