#!/usr/bin/env bash
set -euo pipefail

# Host and background contaminant removal with hostile v2.0.2 (Bowtie2)
# Input : results/02_fastp/<sample>_R{1,2}.clean.fastq.gz
# Output: results/03_hostile/<sample>/R{1,2}.clean.fq.gz
# Usage : ./03_hostile_deplete.sh -s config/samplesheet.tsv \
#            -i /path/to/hostile_index [-o results/03_hostile] [-t 16]

SAMPLESHEET=""
HOSTILE_INDEX=""
OUTDIR="results/03_hostile"
FASTP_DIR="results/02_fastp"
THREADS=16
CONDA_ENV="hostile"

usage() { echo "Usage: $0 -s samplesheet.tsv -i hostile_index [-o outdir] [-f fastp_dir] [-t threads] [-e conda_env]"; exit 1; }

while getopts "s:i:o:f:t:e:h" opt; do
  case $opt in
    s) SAMPLESHEET="$OPTARG" ;;
    i) HOSTILE_INDEX="$OPTARG" ;;
    o) OUTDIR="$OPTARG" ;;
    f) FASTP_DIR="$OPTARG" ;;
    t) THREADS="$OPTARG" ;;
    e) CONDA_ENV="$OPTARG" ;;
    h|*) usage ;;
  esac
done

[[ -z "$SAMPLESHEET"  ]] && usage
[[ -z "$HOSTILE_INDEX" ]] && usage
[[ ! -f "$SAMPLESHEET"  ]] && { echo "ERROR: samplesheet not found: $SAMPLESHEET" >&2; exit 1; }
[[ ! -d "$HOSTILE_INDEX" ]] && { echo "ERROR: hostile index dir not found: $HOSTILE_INDEX" >&2; exit 1; }

mkdir -p "$OUTDIR" logs

conda run -n "$CONDA_ENV" hostile --version >/dev/null || \
  { echo "ERROR: hostile not in env '$CONDA_ENV'" >&2; exit 1; }

tail -n +2 "$SAMPLESHEET" | while IFS=$'\t' read -r sample_id r1 r2 ward facility group; do
  [[ -z "${sample_id:-}" ]] && continue
  in_r1="$FASTP_DIR/${sample_id}_R1.clean.fastq.gz"
  in_r2="$FASTP_DIR/${sample_id}_R2.clean.fastq.gz"
  [[ -f "$in_r1" ]] || { echo "ERROR: missing $in_r1" >&2; exit 1; }
  [[ -f "$in_r2" ]] || { echo "ERROR: missing $in_r2" >&2; exit 1; }

  # Per-sample output directory prevents any chance of overwrite
  mkdir -p "$OUTDIR/${sample_id}"

  echo "[$(date +%T)] hostile: $sample_id"
  conda run -n "$CONDA_ENV" hostile clean \
    --fastq1 "$in_r1" \
    --fastq2 "$in_r2" \
    --aligner bowtie2 \
    --index "$HOSTILE_INDEX" \
    --threads "$THREADS" \
    --rename \
    --reorder \
    --force \
    "$OUTDIR/${sample_id}/" \
    > "logs/hostile_${sample_id}.json" 2>&1
done

echo "hostile complete: $OUTDIR"
