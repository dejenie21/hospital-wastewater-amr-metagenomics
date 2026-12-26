#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# 06_quast_assess.sh
#
# Assembly quality assessment with QUAST v5.3.0
# for all MEGAHIT co-assemblies (script 05 output).
#
# Input : results/05_megahit/*/*.contigs.fa
# Output: results/06_quast/report.html
#         results/06_quast/transposed_report.tsv
#         results/06_quast/logs/quast.log
# =============================================================================

MEGAHIT_DIR="results/05_megahit"
OUTDIR="results/06_quast"
THREADS=32
MIN_CONTIG=1000
EST_REF_SIZE=5000000
CONDA_ENV="quast"

usage() {
  cat <<EOF
Usage: $0 [-i megahit_dir] [-o outdir] [-t threads] [-e conda_env]
          [-l min_contig] [-r est_ref_size]

Defaults:
  -i  ${MEGAHIT_DIR}
  -o  ${OUTDIR}
  -t  32
  -e  ${CONDA_ENV}
  -l  1000
  -r  5000000
EOF
  exit 1
}

while getopts "i:o:t:e:l:r:h" opt; do
  case $opt in
    i) MEGAHIT_DIR="$OPTARG" ;;
    o) OUTDIR="$OPTARG" ;;
    t) THREADS="$OPTARG" ;;
    e) CONDA_ENV="$OPTARG" ;;
    l) MIN_CONTIG="$OPTARG" ;;
    r) EST_REF_SIZE="$OPTARG" ;;
    h|*) usage ;;
  esac
done

[[ -d "$MEGAHIT_DIR" ]] || { echo "ERROR: megahit dir not found: $MEGAHIT_DIR" >&2; exit 1; }
conda run -n "$CONDA_ENV" quast.py --version >/dev/null 2>&1 || \
  { echo "ERROR: quast.py not in env '$CONDA_ENV'" >&2; exit 1; }

mkdir -p "$OUTDIR/logs"

mapfile -t CONTIG_FILES < <(find "$MEGAHIT_DIR" -mindepth 2 -maxdepth 2 \
                                -name '*.contigs.fa' -size +0 | sort)
n=${#CONTIG_FILES[@]}
echo "[$(date +%T)] Found ${n} assembly file(s) in $MEGAHIT_DIR"
if [[ "$n" -eq 0 ]]; then
  echo "ERROR: no *.contigs.fa files found under $MEGAHIT_DIR" >&2; exit 1
fi

# Build comma-joined labels from parent directory name (= composite group)
LABELS=""
for f in "${CONTIG_FILES[@]}"; do
  label=$(basename "$(dirname "$f")")
  LABELS="${LABELS}${label},"
done
LABELS="${LABELS%,}"

echo "[$(date +%T)] Assemblies: ${n}"
echo "[$(date +%T)] Labels    : ${LABELS}"

# QUAST with -f (force) so re-runs overwrite instead of aborting
echo "[$(date +%T)] Running QUAST (threads=${THREADS} min_contig=${MIN_CONTIG} est_ref=${EST_REF_SIZE})"
conda run -n "$CONDA_ENV" quast.py \
  -f \
  "${CONTIG_FILES[@]}" \
  -o "$OUTDIR" \
  -t "$THREADS" \
  --min-contig "$MIN_CONTIG" \
  --est-ref-size "$EST_REF_SIZE" \
  --labels "$LABELS" \
  2>&1 | tee "${OUTDIR}/logs/quast.log"

# Summary
if [[ -f "${OUTDIR}/transposed_report.tsv" ]]; then
  echo ""
  echo "=== QUAST transposed_report.tsv ==="
  column -t -s $'\t' "${OUTDIR}/transposed_report.tsv" | head -20
  echo ""
  echo "Full report: ${OUTDIR}/report.html"
  echo "Transposed : ${OUTDIR}/transposed_report.tsv"
else
  echo "ERROR: QUAST did not produce transposed_report.tsv" >&2; exit 1
fi
