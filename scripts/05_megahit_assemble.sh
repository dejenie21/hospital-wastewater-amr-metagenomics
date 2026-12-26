#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# 05_megahit_assemble.sh
#
# De novo co-assembly of each composite group using MEGAHIT v1.2.9.
# Optimized for interleaved 75 bp paired-end BBnorm-normalized reads
# produced by script 04.
#
# Input : results/04_bbnorm/<group>.fastq.gz    (interleaved, 15 groups)
# Output: results/05_megahit/<group>/<group>.contigs.fa
#         results/05_megahit/assembly_summary.csv
#         results/05_megahit/logs/<group>.megahit.log
#
# Parameters (per METHODS):
#   --k-min 21 --k-max 71 --k-step 10
#   --min-count 1                     (required for normalized data)
#   --min-contig-len 1000             (binning quality)
#   -t 32
# =============================================================================

BBNORM_DIR="results/04_bbnorm"
OUTDIR="results/05_megahit"
THREADS=32
K_MIN=21
K_MAX=71
K_STEP=10
MIN_COUNT=1
MIN_CONTIG_LEN=1000
CONDA_ENV="megahit"

usage() {
  cat <<EOF
Usage: $0 [-i bbnorm_dir] [-o outdir] [-t threads] [-e conda_env]
          [-a k_min] [-z k_max] [-s k_step] [-c min_count] [-l min_contig_len]

Defaults:
  -i  ${BBNORM_DIR}
  -o  ${OUTDIR}
  -t  32
  -e  ${CONDA_ENV}
  -a  21    -z 71    -s 10
  -c  1     -l 1000
EOF
  exit 1
}

while getopts "i:o:t:e:a:z:s:c:l:h" opt; do
  case $opt in
    i) BBNORM_DIR="$OPTARG" ;;
    o) OUTDIR="$OPTARG" ;;
    t) THREADS="$OPTARG" ;;
    e) CONDA_ENV="$OPTARG" ;;
    a) K_MIN="$OPTARG" ;;
    z) K_MAX="$OPTARG" ;;
    s) K_STEP="$OPTARG" ;;
    c) MIN_COUNT="$OPTARG" ;;
    l) MIN_CONTIG_LEN="$OPTARG" ;;
    h|*) usage ;;
  esac
done

LOGDIR="${OUTDIR}/logs"
mkdir -p "$OUTDIR" "$LOGDIR"

[[ -d "$BBNORM_DIR" ]] || { echo "ERROR: input dir not found: $BBNORM_DIR" >&2; exit 1; }
conda run -n "$CONDA_ENV" megahit --version >/dev/null 2>&1 || \
  { echo "ERROR: megahit not in env '$CONDA_ENV'" >&2; exit 1; }

# Discover interleaved fastq files
mapfile -t FASTQS < <(find "$BBNORM_DIR" -maxdepth 1 -name '*.fastq.gz' -size +0 | sort)
n_inputs=${#FASTQS[@]}
echo "[$(date +%T)] Found ${n_inputs} input file(s) in $BBNORM_DIR"
if [[ "$n_inputs" -eq 0 ]]; then
  echo "ERROR: no *.fastq.gz files in $BBNORM_DIR" >&2; exit 1
fi

SUMMARY_CSV="${OUTDIR}/assembly_summary.csv"
printf 'group,n_contigs,total_bp,n50,min_contig_len,k_min,k_max,k_step,min_count,threads,contigs_path\n' > "$SUMMARY_CSV"

# ---------------------------------------------------------------------------
# Assembly loop
# ---------------------------------------------------------------------------
for fq in "${FASTQS[@]}"; do
  group_name=$(basename "$fq" .fastq.gz)
  assembly_dir="${OUTDIR}/${group_name}"
  log_file="${LOGDIR}/${group_name}.megahit.log"
  final_contigs="${assembly_dir}/${group_name}.contigs.fa"

  echo "================================================================"
  echo "[$(date +%F' '%T)] Group: ${group_name}"

  if [[ -s "$final_contigs" ]]; then
    n=$(grep -c '^>' "$final_contigs" || true)
    echo "[SKIP] ${final_contigs} already exists (${n} contigs)"
  else
    mkdir -p "$assembly_dir"
    echo "[$(date +%T)] MEGAHIT: k=${K_MIN}-${K_MAX}/${K_STEP} min_count=${MIN_COUNT} min_contig_len=${MIN_CONTIG_LEN} threads=${THREADS}"
    conda run -n "$CONDA_ENV" megahit \
      --12 "$fq" \
      --k-min "$K_MIN" \
      --k-max "$K_MAX" \
      --k-step "$K_STEP" \
      --min-count "$MIN_COUNT" \
      --min-contig-len "$MIN_CONTIG_LEN" \
      -t "$THREADS" \
      --out-dir "$assembly_dir" \
      --out-prefix "$group_name" \
      2>&1 | tee "$log_file"
  fi

  if [[ ! -s "$final_contigs" ]]; then
    echo "ERROR: assembly failed for ${group_name} — no contigs written" >&2
    continue
  fi

  # Stats: contig count, total bp, N50 (awk, faster than Python on large files)
  n=$(grep -c '^>' "$final_contigs" || true)
  total_bp=$(awk '/^>/ {next} {s += length($0)} END {print s+0}' "$final_contigs")
  n50=$(awk '
    /^>/ { if (l > 0) print l; l = 0; next }
    { l += length($0) }
    END  { if (l > 0) print l }
  ' "$final_contigs" \
    | sort -rn \
    | awk '
      { a[NR] = $1; t += $1 }
      END {
        half = t/2; c = 0
        for (i = 1; i <= NR; i++) {
          c += a[i]
          if (c >= half) { print a[i]; exit }
        }
        print 0
      }')

  printf '%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%s\n' \
    "$group_name" "$n" "$total_bp" "$n50" "$MIN_CONTIG_LEN" \
    "$K_MIN" "$K_MAX" "$K_STEP" "$MIN_COUNT" "$THREADS" "$final_contigs" \
    >> "$SUMMARY_CSV"

  echo "[$(date +%T)] Done ${group_name}: ${n} contigs, ${total_bp} bp, N50=${n50}"
done

echo ""
echo "================================================================"
echo "Summary: ${SUMMARY_CSV}"
column -t -s, "$SUMMARY_CSV" 2>/dev/null || cat "$SUMMARY_CSV"
echo ""
echo "Contigs are ready for QUAST (script 06):"
find "$OUTDIR" -mindepth 2 -maxdepth 2 -name '*.contigs.fa' | sort
