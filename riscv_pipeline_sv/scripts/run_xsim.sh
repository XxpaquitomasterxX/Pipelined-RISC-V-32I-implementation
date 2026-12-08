#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Run the testbenches with the Vivado simulator (xsim).
# Source Vivado first, e.g.:  source /tools/Xilinx/Vivado/<version>/settings64.sh
#   ./scripts/run_xsim.sh               -> all_modules_tb
#   ./scripts/run_xsim.sh hazard_unit   -> only hazard_unit_tb
# -----------------------------------------------------------------------------
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOP="${1:-all_modules}_tb"
[ "$TOP" = "all_modules_tb_tb" ] && TOP="all_modules_tb"
mkdir -p "$ROOT/sim_out"
cd "$ROOT/sim_out"
FILES=$(grep -v '^//' "$ROOT/scripts/files.f" | sed "s#^#$ROOT/#")
xvlog -sv $FILES
xelab -debug typical -top "$TOP" -snapshot "${TOP}_snap"
xsim "${TOP}_snap" -R
