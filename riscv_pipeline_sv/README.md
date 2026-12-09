# RV32I 5-stage pipelined core — SystemVerilog RTL and testbenches

Implementation of *RISC-V RV32I Pipelined Microcontroller — Architecture Specification v1.0*
(Proyecto Corto 3). Every design module is in `src/<module>.sv`; its testbench is in
`tb/<module>_tb.sv`.

## Layout

| Folder | Contents |
|---|---|
| `src/` | `riscv_pkg.sv` (shared constants, SR-16) and the 31 design modules |
| `tb/` | `tb_pkg.sv` (checker + RV32I instruction encoders), one `<module>_tb.sv` per module, `all_modules_tb.sv` (regression) |
| `scripts/` | `files.f` (compile order), `run_iverilog.sh`, `run_xsim.sh` (Vivado), `run_vcs.sh` |

### Design hierarchy (Table 4.1)

* **Level 1:** `riscv_mcu_top`
* **Level 2:** `if_stage`, `if_id_reg`, `id_stage`, `id_ex_reg`, `exe_stage`, `ex_mem_reg`,
  `mem_stage`, `mem_wb_reg`, `wb_stage`, `hazard_unit`, `forwarding_unit`, `branch_prediction_unit`
* **Level 4 elements:** `register`, `adder`, `mux`, `regfile`, `imm_gen`, `main_decoder`,
  `alu_decoder`, `alu`, `branch_cmp`, `jump_branch_decoder`, `lsb_clear`, `mem`, `byte_selector`,
  `load_ext`, `next_pc_ctrl`, `branch_check`, `bht`, `btb`

Reuse (SR-13): one parametrized `register` builds the PC, every pipeline-register field and every
BHT/BTB entry; one `mux` (parameter `NUM_INPUTS` = 2, 3, 4 or 64) is used for all muxes; one
`adder`, one `mem` (instruction and data memory) and one `jump_branch_decoder` (ID and EXE
instances). Decoder validation of Table 5.3 is a single function `riscv_pkg::is_valid_instr`
shared by `main_decoder` and `alu_decoder`.

## Running the tests

```bash
./scripts/run_iverilog.sh                 # all testbenches concurrently (fork/join, VR-06)
./scripts/run_iverilog.sh alu             # one testbench: alu_tb
./scripts/run_iverilog.sh riscv_mcu_top   # core-level test only
./scripts/run_xsim.sh                     # same with Vivado xsim (source settings64.sh first)
./scripts/run_vcs.sh                      # same with Synopsys VCS
```

Every testbench is self-checking and ends with `[<name>_tb] PASS` or `FAIL (n errors)`;
`all_modules_tb` prints one `OVERALL RESULT`.

## How the testbenches avoid bias (VR-08)

* Expected values come from the specification tables (literal values such as `4'b0001` for SUB),
  not from `riscv_pkg`, so a wrong constant in the RTL package cannot hide itself.
* Instructions are built with `tb_pkg` encoders written from the RISC-V ISA formats.
* `riscv_mcu_top_tb` contains:
  * a directed program for every scenario of Tables 10.7 (HZ-01…12), 11.5 (FW-01…09) and
    12.10 (BP-01…09), each checking results, forwarding selects, stall / misprediction / jump /
    predictor-update counts and the **cycle count** `3 + n + stalls + mispredictions + 2·jumps`
    (Sections 6.2, 12.9);
  * a golden instruction-set simulator, written from the ISA and Sections 5.3 / 8, that runs
    the same program; all 32 registers and the whole data memory must match (FR-08);
  * a reference model of the 1-bit BHT + BTB (Section 12) used to predict the mispredictions of a
    mixed program that uses all 37 instructions, invalid encodings, unaligned accesses, loops,
    calls and every hazard type.
* The core test was mutation-checked: injected RTL bugs (missing stall term, swapped forwarding
  priority, missing register-file bypass, BTB written on not-taken, wrong JALR base, …) all make it
  FAIL.

Verified with Icarus Verilog 12 (full regression) and Verilator 5.020 (each testbench standalone).

## Notes and deviations

1. **Testbench names** follow the requested `<module>_tb` (file `<module>_tb.sv`) instead of the
   spec's `tb_<module>` (VR-05). DUT instances keep the `dut_<module>` names.
2. **mux ports:** the data inputs are one packed array `i_d` (`i_d[0]` = d0 …) so `NUM_INPUTS` can
   be any value; connect with `.i_d({d3, d2, d1, d0})`. A select code with no input returns d0.
3. **Spec inconsistency, Section 12.9:** the text says the loop branch costs 2 cycles per loop
   execution "plus 1 the very first time". With the 1-bit predictor of Table 12.1 the first run
   also mispredicts exactly twice (first taken iteration + exit), which is what scenario BP-03 in
   Table 12.10 says. The testbench follows Table 12.10 / 12.1 (2 per run). Suggest correcting
   the sentence in 12.9.
4. A stall that happens in the same cycle as a JAL/JALR redirect (HZ-09) costs no cycle, so the
   testbench counts stall cycles as `~if_id_en & ~exe_redirect`.
5. Icarus prints `sorry: constant selects in always_* processes ...` notes; they are harmless.
   Verilator 5.020 runs every testbench on its own but crashes on the combined
   `all_modules_tb` (simulator limitation with many concurrent hierarchical task calls); use
   Icarus, xsim or VCS for the combined run.
6. Generated `.hex` program files (one byte per line, VR-07) are written by the testbenches into
   the simulation directory and loaded with `$readmemh`.
