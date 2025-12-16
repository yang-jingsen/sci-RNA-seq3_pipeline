#!/usr/bin/env bash
set -euo pipefail

input_folder=$1
sample_ID=$2
output_folder=$3
RT_barcode_file=$4
core=$5

mkdir -p "$output_folder"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="${PYTHON:-python3}"
PY_SCRIPT="${FILTER_R2_RT_PY:-$SCRIPT_DIR/filter_trimmed_R2_RT_bc.py}"

"$PYTHON" "$PY_SCRIPT" "$input_folder" "$sample_ID" "$output_folder" "$RT_barcode_file" "$core"
echo "All analysis done."
