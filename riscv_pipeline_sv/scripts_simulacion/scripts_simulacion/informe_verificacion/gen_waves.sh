#!/usr/bin/env bash
# Copia cada testbench con $dumpfile/$dumpvars y un contador de comprobaciones,
# compila con Icarus Verilog y simula. No modifica el repositorio.
#   bash gen_waves.sh <ruta a riscv_pipeline_sv> <carpeta de salida>
set -e
SRC="$(cd "$1" && pwd)"; OUT="$(mkdir -p "$2" && cd "$2" && pwd)"
mkdir -p "$OUT/tb"
# tb_pkg con contador de comprobaciones (cada llamada a check()/check_w() suma 1)
sed -e 's/^package tb_pkg;/package tb_pkg;\n  int n_checks = 0;/' \
    -e '/function automatic int check\(_w\)\?(/,/);/ s/);$/);\n    n_checks++;\n    $display("[CHK] %0.3f|%s|%0h|%0h", $realtime, name, actual, expected);/' \
    "$SRC/tb/tb_pkg.sv" > "$OUT/tb/tb_pkg.sv"
RTL=$(grep -v '^//' "$SRC/scripts/files.f" | grep '^src/' | sed "s#^#$SRC/#")
TBS=$(ls "$SRC"/tb/*_tb.sv | xargs -n1 basename | sed 's/\.sv$//' | grep -v all_modules_tb)
for TB in $TBS; do
  # antes del ultimo endmodule: volcado VCD y numero de comprobaciones al terminar
  awk -v tb="$TB" '{l[NR]=$0} /^endmodule/{last=NR} END{for(i=1;i<=NR;i++){ if(i==last){
     print "  initial begin $dumpfile(\"" tb ".vcd\"); $dumpvars(0, " tb "); end";
     print "  final $display(\"[CHECKS] %0d\", tb_pkg::n_checks);" } print l[i]}}' \
     "$SRC/tb/$TB.sv" > "$OUT/tb/$TB.sv"
done
cd "$OUT"
for TB in $TBS; do
  iverilog -g2012 -o "$TB.vvp" -s "$TB" $RTL tb/tb_pkg.sv "tb/$TB.sv" 2>&1 | grep -v "constant selects" || true
  vvp -n "$TB.vvp" > "$TB.log" 2>&1 || true
  echo "$TB: $(grep -E '\] (PASS|FAIL)' "$TB.log" | tail -1) $(grep CHECKS "$TB.log")"
done
