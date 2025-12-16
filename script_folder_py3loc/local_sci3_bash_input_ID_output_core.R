suppressPackageStartupMessages(library(BiocParallel))

args <- commandArgs(trailingOnly=TRUE)

bash_script  <- args[1]
input_folder <- args[2]
sample_ID    <- args[3]
output_folder<- args[4]
core         <- as.numeric(args[5])

others <- character(0)
if (length(args) > 5) {
  others <- args[6:length(args)]
}

cat("script:", bash_script, "\n")
cat("input folder:", input_folder, "\n")
cat("sample ID:", sample_ID, "\n")
cat("output folder:", output_folder, "\n")
cat("core number:", core, "\n")
if (length(others) > 0) cat("other arguments:", paste(others, collapse=" "), "\n")

sample_name <- read.csv(sample_ID, header=FALSE)$V1

if (!dir.exists(output_folder)) dir.create(output_folder, recursive=TRUE)

function_sample <- function(sample) {
  # 等价于：bash <bash_script> <input_folder> <sample> <output_folder> <others...>
  cmd  <- "bash"
  argv <- c(bash_script, input_folder, sample, output_folder, others)

  cat("\n", cmd, paste(argv, collapse=" "), "\n")
  # intern=TRUE 等价行为：抓取 stdout；你原版就是这么做的
  out <- system2(cmd, args=argv, stdout=TRUE, stderr=TRUE)
  cat(out, sep="\n")
  invisible(out)
}

bplapply(
  sample_name,
  function(x) function_sample(x),
  BPPARAM = MulticoreParam(workers = core)
)

cat("\nAll sample are processed.\n")
