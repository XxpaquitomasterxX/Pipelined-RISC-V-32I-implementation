#!/usr/bin/env bash
# Genera el informe de verificacion (simulaciones + figuras + PDF).
#   bash generar_informe.sh <ruta a riscv_pipeline_sv> [salida.pdf]
# Requisitos: Icarus Verilog 12 (iverilog, vvp), Python 3 con matplotlib y reportlab.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="${1:?uso: bash generar_informe.sh <ruta a riscv_pipeline_sv> [salida.pdf]}"
OUT="${2:-Informe_Verificacion_Proyecto3_DSD.pdf}"
BUILD="$(mktemp -d)/build"
bash "$HERE/gen_waves.sh" "$SRC" "$BUILD"
python3 "$HERE/report.py" "$BUILD" "$OUT"
echo "PDF: $OUT   (VCD, logs y figuras en $BUILD)"
