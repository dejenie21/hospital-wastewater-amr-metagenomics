#!/usr/bin/env bash
set -euo pipefail

# Raw read quality control: FastQC v0.11.9 + MultiQC v1.12
# Runs inside the `qc` conda env (pinned in envs/qc.yaml)
# Usage: ./01_qc_fastqc_multiqc.sh -s config/samplesheet.tsv [-o results/01_fastqc] [-t 8]

SAMPLESHEET=""
OUTDIR="results/01_fastqc"
THREADS=8
CONDA_ENV="qc"

usage() { echo "Usage: $0 -s samplesheet.tsv [-o outdir] [-t threads] [-e conda_env]"; exit 1; }

while getopts "s:o:t:e:h" opt; do
  case $opt in
    s) SAMPLESHEET="$OPTARG" ;;
    o) OUTDIR="$OPTARG" ;;
    t) THREADS="$OPTARG" ;;
    e) CONDA_ENV="$OPTARG" ;;
    h|*) usage ;;
  esac
done

[[ -z "$SAMPLESHEET" ]] && usage
[[ ! -f "$SAMPLESHEET" ]] && { echo "ERROR: samplesheet not found: $SAMPLESHEET" >&2; exit 1; }

mkdir -p "$OUTDIR/fastqc" "$OUTDIR/multiqc" logs

# Verify conda env has the tools
conda run -n "$CONDA_ENV" fastqc --version  >/dev/null || { echo "ERROR: fastqc not in env '$CONDA_ENV'" >&2; exit 1; }
conda run -n "$CONDA_ENV" multiqc --version >/dev/null || { echo "ERROR: multiqc not in env '$CONDA_ENV'" >&2; exit 1; }

tail -n +2 "$SAMPLESHEET" | while IFS=$'\t' read -r sample_id r1 r2 ward facility group; do
  [[ -z "${sample_id:-}" ]] && continue
  echo "[$(date +%T)] FastQC: $sample_id"
  conda run -n "$CONDA_ENV" fastqc -t "$THREADS" -o "$OUTDIR/fastqc" "$r1" "$r2" \
    2> "logs/fastqc_${sample_id}.log"
done

echo "[$(date +%T)] MultiQC aggregation"
conda run -n "$CONDA_ENV" multiqc -f -o "$OUTDIR/multiqc" "$OUTDIR/fastqc" \
  2> logs/multiqc_qc.log

echo "QC complete: $OUTDIR"
