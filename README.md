# Pipelined-RISC-V-32I-implementation
**Project 3 – Digital Systems Design (Diseño de Sistemas Digitales)**

**Team members:**
- Daniela Pacheco
- Sebastián Meneses
- María Paula Ramírez

**Project explanation video (in Spanish):** https://youtu.be/PDeITQO9I-A?si=AtBDeyOMW2Of_BLY

This repository contains a SystemVerilog implementation of a **RISC-V RV32I processor with a five-stage pipelined microarchitecture** (IF, ID, EXE, MEM and WB). The project assignment requires three units, and the processor includes all of them:

- a **hazard detection unit**;
- a **forwarding unit**;
- a **branch prediction unit**.

The design follows Chapter 4 of Patterson and Hennessy, *Computer Organization and Design, RISC-V Edition*, and builds on the single-cycle processor developed in class. It was developed with the AI-assisted design framework proposed in the assignment, which has these steps:

1. Functional specification.
2. Architecture document.
3. Human review.
4. Module-by-module RTL generation.
5. Testbenches derived from the specification (not from the RTL).
6. Validation by simulation.

---

## Repository contents

| Path | Contents |
|---|---|
| [`riscv_pipeline_sv/`](riscv_pipeline_sv/) | Processor source code: RTL, testbenches and simulation scripts. |
| `riscv_pipeline_sv/src/` | `riscv_pkg.sv` (shared constants) and the 31 design modules. |
| `riscv_pipeline_sv/tb/` | `tb_pkg.sv` (checker functions and RV32I instruction encoders), one `<module>_tb.sv` testbench per module, and `all_modules_tb.sv` (full regression). |
| `riscv_pipeline_sv/scripts/` | `files.f` (compile order) and run scripts for Icarus Verilog, Vivado xsim and Synopsys VCS. |
| [`Documentación/Archivo de documentación y especificaciones del Proyecto 3.docx`](<Documentación/Archivo de documentación y especificaciones del Proyecto 3.docx>) | Architecture specification of the pipelined processor (the architecture document of the design framework). |
| [`Documentación/Informe de Verificación (bancos de prueba)-Proyecto3.pdf`](<Documentación/Informe de Verificación (bancos de prueba)-Proyecto3.pdf>) | Verification report: every testbench with its waveforms and checks. |
| `riscv_pipeline_sv/scripts_simulacion/` | Python/shell scripts that regenerate the verification report and run the mutation tests. |
| [`Diagramas/`](Diagramas/) | Diagrams of the datapath, the pipeline registers, and the control path with its modules. |
| [`Proyectos_Proyecto_Corto_03.pdf`](Proyectos_Proyecto_Corto_03.pdf) | Project assignment. |

---

## Architecture

### Pipeline stages

| Stage | Function |
|---|---|
| **IF** | Fetches the instruction at the PC. In the same cycle it gets a prediction from the branch predictor and selects the next PC. |
| **ID** | Decodes the instruction, reads the register file, builds the immediate and generates the control signals. It also **resolves conditional branches**: it compares the operands, computes the target, checks for a misprediction and updates the predictor. |
| **EXE** | Performs the ALU operation on forwarded operands and computes the JAL/JALR/AUIPC target. JAL and JALR redirect the PC from this stage. |
| **MEM** | Reads or writes the data memory and extends loaded values. |
| **WB** | Selects the result and writes it into the register file. |

Four pipeline registers separate the stages: IF/ID, ID/EX, EX/MEM and MEM/WB. All four are built from the generic `register` module. When there are no hazards, the processor completes one instruction per cycle, with an ideal CPI of 1 and a latency of 5 cycles. Software gets the same results as on the single-cycle processor, without delay slots or compiler-inserted NOPs.

### Pipeline control units

- **Hazard detection unit (`hazard_unit`).** It stalls the pipeline for one cycle in two cases:
  - a load-use hazard, which forwarding cannot resolve;
  - a branch in ID that needs an operand that is not available yet.

  It also turns ID and EXE redirects into flushes of the wrong-path instructions.
- **Forwarding unit (`forwarding_unit`).** It forwards results from EX/MEM and MEM/WB to the ALU operands and the store data. It also forwards from EX/MEM to the branch comparator in ID. In addition, the register file has an internal bypass: a register read in the same cycle as a write to it returns the new value.
- **Branch prediction unit (`branch_prediction_unit`).** It has two parts:
  - a **1-bit BHT**, the "last-time" predictor, with 64 entries indexed by `PC[7:2]`;
  - a **BTB** that supplies the predicted target.

  Predictions are made in IF and branches are resolved in ID, so a misprediction costs 1 cycle. JAL and JALR are not predicted: they are resolved in EXE and cost 2 cycles.

### Other features

| Feature | Value |
|---|---|
| Instruction set | Full RV32I. FENCE, PAUSE, ECALL and EBREAK are decoded as NOPs. Invalid encodings do not change the architectural state. |
| Memories | Harvard organization, with separate 4 KiB instruction and data memories. Address bits `[11:0]` are used, and unaligned accesses are supported. |
| Register file | 32 × 32 bits. `x0` is hardwired to 0. Includes the internal bypass. |
| Clock and reset | A single clock (`i_clk`, rising edge) and an asynchronous active-low reset (`i_rst_n`). After reset the PC is `0x0000_0000`. |
| Reuse | One parametrized `register` builds the PC, the pipeline registers and the BHT/BTB entries. One parametrized `mux` (2, 3, 4 or 64 inputs) is used everywhere. One `mem` module is used for both memories. |

### Module hierarchy

- **Level 1:** `riscv_mcu_top`
- **Level 2:**
  - stages: `if_stage`, `id_stage`, `exe_stage`, `mem_stage`, `wb_stage`;
  - pipeline registers: `if_id_reg`, `id_ex_reg`, `ex_mem_reg`, `mem_wb_reg`;
  - units: `hazard_unit`, `forwarding_unit`, `branch_prediction_unit`.
- **Level 4 (basic elements):** `register`, `adder`, `mux`, `regfile`, `imm_gen`, `main_decoder`, `alu_decoder`, `alu`, `branch_cmp`, `jump_branch_decoder`, `lsb_clear`, `mem`, `byte_selector`, `load_ext`, `next_pc_ctrl`, `branch_check`, `bht`, `btb`

---

## How to simulate

### Requirements

You need one of these simulators:

- **Icarus Verilog 12 or later**, the simulator used for verification. On Ubuntu, install it with `sudo apt install iverilog`.
- Vivado xsim.
- Synopsys VCS.

### Running the testbenches

Run the scripts from the `riscv_pipeline_sv/` folder:

```bash
cd riscv_pipeline_sv
bash scripts/run_iverilog.sh                  # full regression (all 31 testbenches)
bash scripts/run_iverilog.sh alu              # a single testbench (alu_tb)
bash scripts/run_iverilog.sh riscv_mcu_top    # core-level test only
bash scripts/run_xsim.sh                      # same with Vivado xsim
bash scripts/run_vcs.sh                       # same with Synopsys VCS
```

Simulation outputs go to `riscv_pipeline_sv/sim_out/`.

Every testbench is self-checking:

- each testbench ends with `[<module>_tb] PASS` or `FAIL (n errors)`;
- the full regression prints a final `OVERALL RESULT` line.

Icarus prints `sorry: constant selects in always_* processes ...` messages. These are only simulator notes and do not affect the results.

---

## Verification

The testbenches follow step 6 of the methodology: their expected values come from the specification tables and the RISC-V instruction formats, not from the RTL code.

**Module tests.** Each of the 31 modules has a directed testbench that covers its normal cases and its corner cases.

**Full-core test (`riscv_mcu_top_tb`).** It includes:

- A directed program for every scenario in the specification:
  - hazards HZ-01 to HZ-12 (Table 10.7);
  - forwarding FW-01 to FW-09 (Table 11.5);
  - branch prediction BP-01 to BP-09 (Table 12.10).

  Each program checks the results, the forwarding selects, and the counts of stalls, mispredictions, jumps and predictor updates. It also checks the exact cycle count: `3 + n + stalls + mispredictions + 2·jumps`.
- A **golden instruction-set simulator (ISS)**, written from the RV32I standard, that runs the same program. At the end, all 32 registers and the whole data memory must match the processor.
- A mixed program that uses all 37 instructions, invalid encodings, unaligned accesses, loops, subroutine calls and every hazard type.

**Regression result** (Icarus Verilog 12, `main` branch):

```
OVERALL RESULT: PASS (31 testbenches)
```

| Level | Testbenches | Result |
|---|---|---|
| Basic elements (level 4) | 18 | PASS |
| Stages and pipeline registers (level 2) | 9 | PASS |
| Hazard, forwarding and prediction units (level 2) | 3 | PASS |
| Full core (level 1) | 1 (HZ, FW and BP scenarios + mixed program) | PASS |

A separate verification report documents every testbench. For each one it shows the simulated waveforms, explains each result and lists the checks in a table.

---

## Notes

- Testbenches are named `<module>_tb` instead of the specification's `tb_<module>`.
- Specification Section 12.9 says the loop branch has an extra penalty "the very first time". With the 1-bit predictor, the first execution also mispredicts exactly twice, which is what scenario BP-03 in Table 12.10 states. The testbench follows Table 12.10.
- Implementation details are in the architecture specification in [`Documentación/`](Documentación/).

