#!/usr/bin/env bash
set -euo pipefail

input_folder=$1
sample=$2
output_folder=$3

mkdir -p "$output_folder"

echo "Trimming sample: $sample"
trim_galore --version
cutadapt --version
pigz --version
python -V

trim_galore "$input_folder"/"$sample"*.gz \
  -a AAAAAAAA \
  --three_prime_clip_R1 1 \
  --cores 4 \
  --gzip \
  -o "$output_folder"

echo "Trimming $sample done."
