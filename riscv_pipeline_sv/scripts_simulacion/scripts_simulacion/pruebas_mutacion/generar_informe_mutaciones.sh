#!/usr/bin/env bash
# Pruebas de mutacion: inyecta cada error en una COPIA del RTL, corre los 31 testbenches
# y genera el PDF. El repositorio no se modifica.
#   bash generar_informe_mutaciones.sh <ruta a riscv_pipeline_sv> [salida.pdf]
# Requisitos: Icarus Verilog 12, Python 3 con matplotlib y reportlab.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
IV="$HERE/../informe_verificacion"
SRC="${1:?uso: bash generar_informe_mutaciones.sh <ruta a riscv_pipeline_sv> [salida.pdf]}"
OUT="${2:-Informe_Pruebas_Mutacion_Proyecto3_DSD.pdf}"
WORK="$(mktemp -d)/mutaciones"
python3 "$HERE/run_mutants.py" "$SRC" "$WORK" "$IV/gen_waves.sh"
python3 "$HERE/informe_mutaciones.py" "$WORK" "$OUT" "$IV"
echo "PDF: $OUT   (resultados en $WORK/results.json)"
