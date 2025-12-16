#!/usr/bin/env bash
set -euo pipefail

input_folder=$1
sample=$2
output_folder=$3
mismatch=$4

mkdir -p "$output_folder"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="${PYTHON:-python3}"
PY_SCRIPT="${RM_DUP_PY:-$SCRIPT_DIR/rm_dup_barcode_UMI.py}"

echo "De-duplicating sample: $sample (mismatch=$mismatch)"
"$PYTHON" "$PY_SCRIPT" "$input_folder/$sample.sam" "$output_folder/$sample.sam" "$mismatch"
echo "De-duplicating $sample done."
