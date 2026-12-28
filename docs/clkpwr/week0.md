# Week 0 - Clock, Reset and Power

## Team Information
- Project: FPGA Project Shakti003
- Team: T08
- Members: Ankur, Dipansh, Abhijeet
- Assigned Area: Clock, Reset and Power (PS6)

## 1. Repository Setup
- GitHub repository created.
- Repository cloned successfully.
- VSD added as collaborator.
- Project folder structure available.
- Repository URL added to the Teams sheet.

## 2. Development Environment

Operating System: Ubuntu 26.04.1 LTS (WSL)

| Tool | Verified Version |
|---|---|
| RISC-V GCC | 14.2.0 |
| Yosys | 0.52 |
| nextpnr-ice40 | 0.9-3 |
| Icarus Verilog | 12.0 |
| Git | 2.53.0 |

All required tools detected using make check-tools.

## 3. Simulation and Firmware Validation

Commands executed:
- make check-tools
- make test
- make images
- make sim

Results:
- Source and memory checks passed.
- RV32I instruction execution verified.
- CPU regression tests passed.
- Register-file tests passed.
- SoC smoke test passed.
- UART banner and GPIO cycle verified in simulation.
- Firmware image generated successfully.

Firmware generation:
- 71 RV32I instructions
- 4 KiB ROM
- 4 KiB RAM

## 4. FPGA Synthesis and Build

Command:
make build

Result: Build completed successfully.

Generated files:
- build/vsd_shakti_top.asc
- build/vsd_shakti_top.bin
- build/vsd_shakti_top.json

## 5. FPGA Resource Utilisation

| Resource | Used | Available | Utilisation |
|---|---:|---:|---:|
| Logic Cells | 4324 | 5280 | 81% |
| RAM Blocks | 12 | 30 | 40% |

## 6. Timing Analysis

| Parameter | Result |
|---|---|
| Target clock frequency | 12 MHz |
| Reported maximum frequency | 14.69 MHz |
| Timing status | PASS |

## 7. Hardware Validation Status

Physical FPGA programming: Pending.

USB-UART hardware output verification: Pending.

Board-running photograph: Pending.

Reason: FPGA Mini board is not yet available to the team. Physical validation will be performed when the board becomes available.

## 8. Conclusion

Software-side development environment setup, simulation,
firmware generation, FPGA synthesis and bitstream generation
have been completed successfully.

Physical FPGA programming and hardware validation remain pending.

