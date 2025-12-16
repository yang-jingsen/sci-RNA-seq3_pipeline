#!/usr/bin/env bash
set -euo pipefail

input_folder=$1
sample=$2
output_folder=$3
barcode_file=$4
cutoff=$5

mkdir -p "$output_folder"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="${PYTHON:-python3}"
PY_SCRIPT="${SAM_SPLIT_PY:-$SCRIPT_DIR/sam_split.py}"

"$PYTHON" "$PY_SCRIPT" "$input_folder/$sample.sam" "$barcode_file" "$output_folder" "$cutoff"
echo "splitting sample done: $sample"
