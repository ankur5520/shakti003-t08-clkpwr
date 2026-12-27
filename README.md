# Shakti-003 | Team 08
## FPGA Clock, Reset and Power Management (PS6)

![Project](https://img.shields.io/badge/Project-Shakti--003-blue)
![Team](https://img.shields.io/badge/Team-08-purple)
![Status](https://img.shields.io/badge/Status-In%20Development-orange)
![HDL](https://img.shields.io/badge/HDL-Verilog-green)

## 1. Project Overview

This repository contains the development work for **Clock, Reset and Power Management (PS6)** under the Shakti-003 FPGA project.

The objective is to develop and integrate a clock, reset and power management subsystem for the Shakti SoC running on the FPGA Mini platform.

The project focuses on understanding the existing SoC implementation, defining control and status registers, developing RTL modules, and validating their functionality through simulation and FPGA testing.

## 2. Project Objectives

The main objectives of Team 08 are:

- Understand the existing Shakti SoC clock and reset architecture.
- Develop a register-based clock control interface.
- Support clock source selection and frequency division.
- Implement individual peripheral clock enable controls.
- Implement reset management and reset-cause reporting.
- Verify functionality through RTL simulation and synthesis.
- Validate the implementation on the FPGA Mini board.

## 3. Main Functional Blocks

| Block | Description |
|---|---|
| Clock Control | Clock source selection |
| Clock Divider | Clock frequency selection |
| Clock Enable | Individual SoC block enable controls |
| Reset Management | Reset control and synchronisation |
| Reset Cause | Reset event status reporting |

*Final register definitions and implementation details will be maintained in the approved hardware specification.*

## 4. Repository Structure

```text
shakti003-t08-clkpwr/
│
├── compat/          # VSD reference compatibility files
├── docs/            # Project documentation
│   └── clkpwr/      # T08-specific documentation
│
├── firmware/        # Reference firmware
├── fm_kit/          # FPGA Mini reference implementation
├── fpga/            # FPGA-related files
├── logs/            # Reference logs
├── prebuilt/        # Prebuilt project files
├── reference/       # Reference materials
├── rtl/             # Reference RTL sources
├── scripts/         # Build and utility scripts
├── tests/           # Reference tests
│
├── Makefile
├── README.md
└── VALIDATION.md
```

**Note:** The existing VSD source files are maintained as reference material. Team 08-specific RTL and verification work should be organised separately from the reference implementation.

## 5. Development Tools

The planned development environment includes:

| Tool | Purpose |
|---|---|
| Icarus Verilog | RTL simulation |
| Yosys | RTL synthesis |
| nextpnr | FPGA place and route |
| RISC-V GCC | Firmware compilation |
| Git and GitHub | Version control and collaboration |

The development environment is being configured on Windows.

## 6. Development Workflow

The project will follow these general stages:

1. Study the existing VSD reference implementation.
2. Define the clock, reset and power management requirements.
3. Prepare and review the register specification.
4. Develop the required RTL modules.
5. Run simulations and verify functionality.
6. Perform synthesis and implementation checks.
7. Validate the design on the FPGA Mini board.

## 7. Team Collaboration

All team members should:

- Work from the latest `main` branch.
- Keep VSD reference files separate from new T08 implementation files.
- Coordinate before modifying shared files.
- Use meaningful commit messages.
- Review changes before merging.
- Document design decisions and verification results.

## 8. Current Project Status

| Milestone | Status |
|---|---|
| GitHub repository setup | Completed |
| VSD reference project integration | Completed |
| Initial development environment | In progress |
| Clock and power register specification | Pending |
| RTL development | Pending |
| RTL simulation | Pending |
| FPGA implementation | Pending |
| Hardware validation | Pending |

## 9. Project Information

**Project:** Shakti-003

**Team:** 08

**Project ID:** PS6

**Work Area:** FPGA Clock, Reset and Power Management

**Platform:** FPGA Mini

**Repository:** [shakti003-t08-clkpwr](https://github.com/ankur5520/shakti003-t08-clkpwr)

---

*This repository is maintained by Shakti-003 Team 08 for the development and validation of the FPGA Clock, Reset and Power Management subsystem.*
