#!/usr/bin/env bash
set -euo pipefail

# Adapter trimming, quality filtering, poly-G trimming, read correction
# Tool: fastp v0.20.1 (in qc env, pinned in envs/qc.yaml)
# Parameters (from METHODS):
#   --detect_adapter_for_pe --cut_front --cut_tail
#   --cut_window_size 4 --cut_mean_quality 20
#   --length_required 50 --poly_g_min_len 10 --correction
# Usage: ./02_fastp_trim.sh -s config/samplesheet.tsv [-o results/02_fastp] [-t 32]

SAMPLESHEET=""
OUTDIR="results/02_fastp"
THREADS=32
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

mkdir -p "$OUTDIR" logs

conda run -n "$CONDA_ENV" fastp --version >/dev/null || { echo "ERROR: fastp not in env '$CONDA_ENV'" >&2; exit 1; }

tail -n +2 "$SAMPLESHEET" | while IFS=$'\t' read -r sample_id r1 r2 ward facility group; do
  [[ -z "${sample_id:-}" ]] && continue
  echo "[$(date +%T)] fastp: $sample_id"
  conda run -n "$CONDA_ENV" fastp \
    -i "$r1" \
    -I "$r2" \
    -o "$OUTDIR/${sample_id}_R1.clean.fastq.gz" \
    -O "$OUTDIR/${sample_id}_R2.clean.fastq.gz" \
    --detect_adapter_for_pe \
    --cut_front \
    --cut_tail \
    --cut_window_size 4 \
    --cut_mean_quality 20 \
    --length_required 50 \
    --poly_g_min_len 10 \
    --correction \
    -w "$THREADS" \
    --html "$OUTDIR/${sample_id}.fastp.html" \
    --json "$OUTDIR/${sample_id}.fastp.json" \
    2> "logs/fastp_${sample_id}.log"
done

echo "fastp complete: $OUTDIR"
