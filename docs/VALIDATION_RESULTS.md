# SHAKTI003 – FPGA Validation Results

## 1. Project Overview

This document records the software environment setup, simulation, synthesis, FPGA resource utilisation and timing validation performed for the SHAKTI003 FPGA project.

**Repository:** `shakti003-t08-clkpwr`

**Validation environment:** Ubuntu 26.04 LTS running through Windows Subsystem for Linux (WSL).

## 2. Development Environment

The following tools have been installed and verified:

| Tool | Verified Version |
|---|---|
| Ubuntu | 26.04.1 LTS |
| RISC-V GCC | 14.2.0 |
| Yosys | 0.52 |
| nextpnr-ice40 | 0.9-3 |
| Icarus Verilog | 12.0 |
| Git | 2.53.0 |
| Python 3 | Installed |
| Make | Installed |

Additional FPGA utilities installed:
- IcePack
- IceProg
- FPGA iCE40 support packages

## 3. Repository Setup

The project repository was successfully cloned.

Repository URL:

`https://github.com/ankur5520/shakti003-t08-clkpwr.git`

Repository status was verified using:

```bash
git status
```

Result: Working tree clean and branch up to date with origin/main.

## 4. Simulation and Firmware Validation

The following commands were executed:

```bash
make check-tools
make test
make images
make sim
```

Results:

- Required development tools detected.
- Source files and memory package checks passed.
- Firmware images generated successfully.
- RV32I instruction execution verified.
- CPU register and instruction checks passed.
- UART banner and GPIO cycle verified in simulation.
- SoC smoke test passed.

Firmware generation reported:

- 71 RV32I instructions.
- 4 KiB ROM.
- 4 KiB RAM.

## 5. FPGA Synthesis and Bitstream Generation

The following command was executed:

```bash
make build
```

Build completed successfully.

Generated files:

| File | Approximate Size |
|---|---:|
| `build/vsd_shakti_top.asc` | 5.4 MB |
| `build/vsd_shakti_top.bin` | 102 KB |
| `build/vsd_shakti_top.json` | 5.7 MB |

The final FPGA bitstream was generated successfully.

## 6. FPGA Resource Utilisation

Results obtained from the nextpnr placement and routing report:

| Resource | Used | Available | Utilisation |
|---|---:|---:|---:|
| Logic Cells | 4324 | 5280 | 81% |
| RAM Blocks | 12 | 30 | 40% |

Additional synthesis statistics:

- SB_LUT4: 3524
- SB_CARRY: 273
- SB_RAM40_4K: 12
- Total synthesis cells: 5209

## 7. Timing Analysis

The reported core clock timing results are:

| Parameter | Result |
|---|---:|
| Target clock frequency | 12 MHz |
| Reported maximum frequency | 14.69 MHz |
| Timing status | PASS |
| Frequency margin | 2.69 MHz |

The nextpnr timing report confirms that the design meets the specified 12 MHz core clock target.

## 8. Synthesis Warnings

Yosys reported seven unique warnings.

Observed warning categories include:

- Legacy Verilog synthesis comments.
- Memory arrays converted into lists of registers.
- ABC internal fanout diagnostics.

The memory conversion warnings reference `rtl/vsd_bus_min.v`, particularly the transaction-control arrays.

These warnings have not been established as functional failures. Further review may be required during optimisation.

## 9. Current Validation Status

| Validation Stage | Status |
|---|---|
| Development environment setup | Completed |
| RISC-V compiler verification | Passed |
| Tool availability checks | Passed |
| Firmware generation | Passed |
| RTL simulation | Passed |
| FPGA synthesis | Completed |
| Placement and routing | Completed |
| Bitstream generation | Completed |
| Timing validation at 12 MHz | Passed |
| Physical FPGA programming | Pending |
| Hardware validation | Pending |

## 10. Conclusion

The software development environment has been successfully established.

The SHAKTI003 design has passed the observed simulation checks, completed FPGA synthesis and placement/routing, and generated the FPGA bitstream.

The reported timing meets the 12 MHz target.

Physical FPGA programming and hardware-level validation remain pending until the FPGA development board is available.

---

**Validation record:** Initial software-side validation  
**Date:** 28 December 2026
