#!/usr/bin/env bash
set -euo pipefail

# ---------------------------
# Usage:
#   ./sci3_main.local.sh \
#     --fastq  /path/to/fastq \
#     --samples /path/to/sample_ID.txt \
#     --out    /path/to/output \
#     --star-index /path/to/STAR_index \
#     --gtf    /path/to/genes.gtf.gz
#
# Optional:
#   --core 15 --samtools-core 4 --cutoff 200 --mismatch 1
#   --rename-fastq 0|1   (default 0; 原脚本会 mv 重命名，风险很大，默认关)
# ---------------------------

# Defaults
CORE=15
SAMTOOLS_CORE=4
CUTOFF=200
MISMATCH=1
RENAME_FASTQ=0

FASTQ_DIR=""
SAMPLE_ID_FILE=""
OUT_DIR=""
STAR_INDEX=""
GTF_FILE=""

# Parse args
while [[ $# -gt 0 ]]; do
  case "$1" in
    --fastq) FASTQ_DIR="$2"; shift 2;;
    --samples) SAMPLE_ID_FILE="$2"; shift 2;;
    --out) OUT_DIR="$2"; shift 2;;
    --star-index) STAR_INDEX="$2"; shift 2;;
    --gtf) GTF_FILE="$2"; shift 2;;
    --core) CORE="$2"; shift 2;;
    --samtools-core) SAMTOOLS_CORE="$2"; shift 2;;
    --cutoff) CUTOFF="$2"; shift 2;;
    --mismatch) MISMATCH="$2"; shift 2;;
    --rename-fastq) RENAME_FASTQ="$2"; shift 2;;
    -h|--help)
      sed -n '1,60p' "$0"; exit 0;;
    *)
      echo "Unknown arg: $1" >&2; exit 1;;
  esac
done

# Validate required args
for v in FASTQ_DIR SAMPLE_ID_FILE OUT_DIR STAR_INDEX GTF_FILE; do
  if [[ -z "${!v}" ]]; then
    echo "Missing required: --${v,,}" >&2
    exit 1
  fi
done

# Resolve script folder (repo/script_folder)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_FOLDER="${SCRIPT_DIR}/script_folder"

# Tools from PATH / current conda env
PYTHON="${PYTHON:-python}"
RSCRIPT_BIN="${RSCRIPT_BIN:-Rscript}"
STAR_BIN="${STAR_BIN:-STAR}"
SAMTOOLS_BIN="${SAMTOOLS_BIN:-samtools}"

# Subscripts (prefer local_*.sh)
R_PAR="${SCRIPT_FOLDER}/local_sci3_bash_input_ID_output_core.R"

TRIM_SH="${SCRIPT_FOLDER}/local_sci3_trim.sh"
FILTER_SH="${SCRIPT_FOLDER}/local_sci3_filter.sh"
RMDUP_NOMISMATCH_SH="${SCRIPT_FOLDER}/local_sci3_rmdup_nomismatch.sh"
RMDUP_SH="${SCRIPT_FOLDER}/local_sci3_rmdup.sh"
SPLIT_SH="${SCRIPT_FOLDER}/local_sci3_split.sh"
FILTER_R2_RT_SH="${SCRIPT_FOLDER}/local_filter_trimmed_R2_RT_bc.sh"

UMI_ATTACH_PY="${SCRIPT_FOLDER}/UMI_barcode_attach_gzipped_with_dic.py"
COUNT_PY="${SCRIPT_FOLDER}/sciRNAseq_count.py"

# Barcode resources
LIG_BARCODE="${SCRIPT_FOLDER}/lig_384_bc.pickle2"
RT_BARCODE="${SCRIPT_FOLDER}/RT_384_bc.pickle2"
BARCODES="${SCRIPT_FOLDER}/combined_384_bc.txt"

echo "== sci3 local pipeline =="
date
echo "FASTQ_DIR       : $FASTQ_DIR"
echo "SAMPLE_ID_FILE  : $SAMPLE_ID_FILE"
echo "OUT_DIR         : $OUT_DIR"
echo "STAR_INDEX      : $STAR_INDEX"
echo "GTF_FILE        : $GTF_FILE"
echo "CORE            : $CORE"
echo "SAMTOOLS_CORE   : $SAMTOOLS_CORE"
echo "CUTOFF          : $CUTOFF"
echo "MISMATCH        : $MISMATCH"
echo "RENAME_FASTQ    : $RENAME_FASTQ"
echo "SCRIPT_FOLDER   : $SCRIPT_FOLDER"
echo

# Quick tool sanity
command -v "$PYTHON" >/dev/null
command -v "$RSCRIPT_BIN" >/dev/null
command -v "$STAR_BIN" >/dev/null
command -v "$SAMTOOLS_BIN" >/dev/null

# ---------------------------
# Step 0: (Optional) rename fastqs
# 原脚本会把 *$sample*r1.fq.gz -> $sample.R1.fastq.gz
# 在本机很危险（不可逆），默认关闭。你确认命名模式一致再开。
# ---------------------------
if [[ "$RENAME_FASTQ" == "1" ]]; then
  echo "Renaming fastq files in: $FASTQ_DIR"
  while read -r sample; do
    [[ -z "$sample" ]] && continue
    echo "  renaming $sample"
    mv "$FASTQ_DIR"/*"$sample"*r1.fq.gz "$FASTQ_DIR/$sample.R1.fastq.gz"
    mv "$FASTQ_DIR"/*"$sample"*r2.fq.gz "$FASTQ_DIR/$sample.R2.fastq.gz"
  done < "$SAMPLE_ID_FILE"
fi

# ---------------------------
# Step 1: UMI attach
# ---------------------------
UMI_ATTACH_OUT="${OUT_DIR}/UMI_attach"
mkdir -p "$UMI_ATTACH_OUT"

echo "Step 1) UMI attach..."
"$PYTHON" "$UMI_ATTACH_PY" \
  "$FASTQ_DIR" "$SAMPLE_ID_FILE" "$UMI_ATTACH_OUT" \
  "$LIG_BARCODE" "$RT_BARCODE" "$CORE"
echo "UMI attach done."
echo

# ---------------------------
# Step 2: Trim read2 (parallel via R script)
# ---------------------------
TRIM_OUT="${OUT_DIR}/trimmed_fastq"
mkdir -p "$TRIM_OUT"

echo "Step 2) Trim..."
"$RSCRIPT_BIN" "$R_PAR" "$TRIM_SH" "$UMI_ATTACH_OUT" "$SAMPLE_ID_FILE" "$TRIM_OUT" "$CORE"
echo "Trim done."
echo

# (Optional) some pipelines also filter trimmed R2 by RT bc here; keep if you use it
# echo "Optional) filter trimmed R2 RT bc..."
# "$RSCRIPT_BIN" "$R_PAR" "$FILTER_R2_RT_SH" "$TRIM_OUT" "$SAMPLE_ID_FILE" "${OUT_DIR}/trimmed_filtered" "$CORE"

# ---------------------------
# Step 3: STAR alignment
# ---------------------------
STAR_OUT="${OUT_DIR}/STAR_alignment"
mkdir -p "$STAR_OUT"

echo "Step 3) STAR alignment..."
"$STAR_BIN" --genomeDir "$STAR_INDEX" --genomeLoad Remove || true

while read -r sample; do
  [[ -z "$sample" ]] && continue
  echo "  Aligning $sample"
  "$STAR_BIN" \
    --runThreadN "$CORE" \
    --outSAMstrandField intronMotif \
    --genomeDir "$STAR_INDEX" \
    --readFilesCommand zcat \
    --readFilesIn "$TRIM_OUT/$sample"*gz \
    --outFileNamePrefix "$STAR_OUT/$sample" \
    --genomeLoad LoadAndKeep
done < "$SAMPLE_ID_FILE"

"$STAR_BIN" --genomeDir "$STAR_INDEX" --genomeLoad Remove || true
echo "STAR done."
echo

# ---------------------------
# Step 4: filter + sort SAM (parallel via R script)
# ---------------------------
FILTERED_SAM="${OUT_DIR}/filtered_sam"
mkdir -p "$FILTERED_SAM"

echo "Step 4) Filter + sort..."
"$RSCRIPT_BIN" "$R_PAR" "$FILTER_SH" "$STAR_OUT" "$SAMPLE_ID_FILE" "$FILTERED_SAM" "$SAMTOOLS_CORE"
echo "Filter+sort done."
echo

# ---------------------------
# Step 5: remove duplicates (exact match)
# ---------------------------
RMDUP1="${OUT_DIR}/rmdup_sam"
mkdir -p "$RMDUP1"

echo "Step 5) rmdup (exact match)..."
"$RSCRIPT_BIN" "$R_PAR" "$RMDUP_NOMISMATCH_SH" "$FILTERED_SAM" "$SAMPLE_ID_FILE" "$RMDUP1" "$CORE" "$MISMATCH"
echo "rmdup exact done."
echo

# ---------------------------
# Step 6: remove duplicates (UMI edit distance)
# ---------------------------
RMDUP2="${OUT_DIR}/rmdup_sam_2"
mkdir -p "$RMDUP2"

echo "Step 6) rmdup (with mismatch)..."
"$RSCRIPT_BIN" "$R_PAR" "$RMDUP_SH" "$RMDUP1" "$SAMPLE_ID_FILE" "$RMDUP2" "$CORE" "$MISMATCH"
echo "rmdup mismatch done."
echo

# ---------------------------
# Step 7: split SAM by barcode
# ---------------------------
SPLIT_OUT="${OUT_DIR}/sam_splitted"
mkdir -p "$SPLIT_OUT"

echo "Step 7) split SAM..."
"$RSCRIPT_BIN" "$R_PAR" "$SPLIT_SH" "$RMDUP2" "$SAMPLE_ID_FILE" "$SPLIT_OUT" "$CORE" "$BARCODES" "$CUTOFF"

cat "$SPLIT_OUT"/*sample_list.txt > "$SPLIT_OUT/All_samples.txt"
cp "$SPLIT_OUT/All_samples.txt" "${OUT_DIR}/barcode_samples.txt"

mkdir -p "${OUT_DIR}/report/barcode_read_distribution"
mv "$SPLIT_OUT"/*.txt "${OUT_DIR}/report/barcode_read_distribution/" 2>/dev/null || true
mv "$SPLIT_OUT"/*.png "${OUT_DIR}/report/barcode_read_distribution/" 2>/dev/null || true

echo "Split done."
echo

# ---------------------------
# Step 8: gene count
# ---------------------------
COUNT_OUT="${OUT_DIR}/report/human_mouse_gene_count"
mkdir -p "$COUNT_OUT"

BARCODE_SAMPLE_LIST="${OUT_DIR}/barcode_samples.txt"

echo "Step 8) gene count..."
"$PYTHON" "$COUNT_PY" "$GTF_FILE" "$SPLIT_OUT" "$BARCODE_SAMPLE_LIST" "$CORE"

cat "$SPLIT_OUT"/*.count  > "$COUNT_OUT/count.MM"   || true
rm -f "$SPLIT_OUT"/*.count || true
cat "$SPLIT_OUT"/*.report > "$COUNT_OUT/report.MM"  || true
rm -f "$SPLIT_OUT"/*.report || true
mv "$SPLIT_OUT"/*_annotate.txt "$COUNT_OUT/" 2>/dev/null || true

echo "All done."
date
