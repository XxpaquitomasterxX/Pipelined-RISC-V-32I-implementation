#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Run the testbenches with Synopsys VCS (primary simulator, VR-03).
#   ./scripts/run_vcs.sh                -> all_modules_tb
#   ./scripts/run_vcs.sh riscv_mcu_top  -> only riscv_mcu_top_tb
# -----------------------------------------------------------------------------
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOP="${1:-all_modules}_tb"
[ "$TOP" = "all_modules_tb_tb" ] && TOP="all_modules_tb"
mkdir -p "$ROOT/sim_out"
cd "$ROOT/sim_out"
FILES=$(grep -v '^//' "$ROOT/scripts/files.f" | sed "s#^#$ROOT/#")
vcs -full64 -sverilog -timescale=1ns/1ps -top "$TOP" -o "simv_$TOP" $FILES
"./simv_$TOP"
