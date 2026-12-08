#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Run the testbenches with Icarus Verilog (>= 12).
#   ./scripts/run_iverilog.sh              -> all_modules_tb (every test, concurrently)
#   ./scripts/run_iverilog.sh alu          -> only alu_tb
#   ./scripts/run_iverilog.sh riscv_mcu_top -> only the core-level test
# Simulation outputs (.vvp, generated .hex programs) go to ./sim_out
# Note: Icarus prints "sorry: constant selects in always_* processes ..." for
# always_comb blocks; it is only a sensitivity-list note, not an error.
# -----------------------------------------------------------------------------
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOP="${1:-all_modules}_tb"
[ "$TOP" = "all_modules_tb_tb" ] && TOP="all_modules_tb"
mkdir -p "$ROOT/sim_out"
cd "$ROOT"
FILES=$(grep -v '^//' scripts/files.f)
iverilog -g2012 -o "sim_out/$TOP.vvp" -s "$TOP" $FILES 2>&1 | grep -v "constant selects" || true
cd sim_out
vvp -n "$TOP.vvp"
