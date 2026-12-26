#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# 04_group_and_bbnorm.sh
#
# Pool de-hosted reads per hospital-ward composite group (15 groups)
# and normalize with BBnorm (BBTools v39.01, target 100x, min 5).
# Also emits group_composition.tsv linking group -> sample -> SRA ID.
#
# Supports TWO hostile output layouts:
#   A) per-sample subdirs:  <hostile_dir>/WW01/R1.clean.fq.gz       (script 03)
#   B) flat files:          <hostile_dir>/WW01_R1.clean_1.fastq.gz  (existing)
#
# Output: results/04_bbnorm/<group>.fastq.gz          (interleaved, normalized)
#         results/04_bbnorm/bbnorm_summary.csv
#         results/04_bbnorm/group_composition.tsv     (provenance)
#         results/04_bbnorm/logs/<group>.bbnorm.log
# =============================================================================

SAMPLESHEET="config/samplesheet.tsv"
SRA_MAP="config/sra_mapping.tsv"
HOSTILE_DIR="results/03_hostile"
OUTDIR="results/04_bbnorm"
BBMAP_DIR="/media/ephi-4/DATADRIVE11/Baye/bbmap"
THREADS=32
TARGET_DEPTH=100
MIN_DEPTH=5
PASSES=2
JAVA_MEM="100g"

usage() {
  cat <<EOF
Usage: $0 [-s samplesheet] [-m sra_map] [-i hostile_dir] [-o outdir]
          [-b bbmap_dir] [-t threads] [-d target_depth] [-n min_depth]
          [-p passes] [-X java_mem]

Defaults:
  -s  ${SAMPLESHEET}
  -m  ${SRA_MAP}
  -i  ${HOSTILE_DIR}
  -o  ${OUTDIR}
  -b  ${BBMAP_DIR}
  -t  32
  -d  100
  -n  5
  -p  2
  -X  100g
EOF
  exit 1
}

while getopts "s:m:i:o:b:t:d:n:p:X:h" opt; do
  case $opt in
    s) SAMPLESHEET="$OPTARG" ;;
    m) SRA_MAP="$OPTARG" ;;
    i) HOSTILE_DIR="$OPTARG" ;;
    o) OUTDIR="$OPTARG" ;;
    b) BBMAP_DIR="$OPTARG" ;;
    t) THREADS="$OPTARG" ;;
    d) TARGET_DEPTH="$OPTARG" ;;
    n) MIN_DEPTH="$OPTARG" ;;
    p) PASSES="$OPTARG" ;;
    X) JAVA_MEM="$OPTARG" ;;
    h|*) usage ;;
  esac
done

BBNORM_BIN="${BBMAP_DIR}/bbnorm.sh"
POOL_DIR="${OUTDIR}/pooled"
LOG_DIR="${OUTDIR}/logs"

[[ -f "$SAMPLESHEET" ]] || { echo "ERROR: samplesheet not found: $SAMPLESHEET" >&2; exit 1; }
[[ -d "$HOSTILE_DIR" ]] || { echo "ERROR: hostile output dir not found: $HOSTILE_DIR" >&2; exit 1; }
[[ -x "$BBNORM_BIN" ]]  || { echo "ERROR: bbnorm.sh not found/executable: $BBNORM_BIN" >&2; exit 1; }
command -v zcat >/dev/null || { echo "ERROR: zcat not in PATH" >&2; exit 1; }

mkdir -p "$OUTDIR" "$POOL_DIR" "$LOG_DIR"

# ---------------------------------------------------------------------------
# Load SRA mapping for provenance (column 1 = sample_id, column 2 = sra_id)
# Works with 4-column or 7-column files; extra columns after col 2 are ignored.
# ---------------------------------------------------------------------------
declare -A SRA_ID
if [[ -f "$SRA_MAP" ]]; then
  while IFS=$'\t' read -r sid sra rest; do
    [[ "$sid" == "sample_id" ]] && continue
    [[ -z "${sid:-}" ]] && continue
    SRA_ID["$sid"]="$sra"
  done < "$SRA_MAP"
  echo "[$(date +%T)] Loaded SRA IDs for ${#SRA_ID[@]} samples from $SRA_MAP"
else
  echo "[$(date +%T)] WARNING: SRA map not found at $SRA_MAP; provenance sra_id column will be NA" >&2
fi

COMP_CSV="${OUTDIR}/group_composition.tsv"
printf 'group\tsample_id\tsra_id\tn_reads_r1\tn_reads_r2\tr1_path\tr2_path\n' > "$COMP_CSV"

# ---------------------------------------------------------------------------
# Locate R1/R2 for a sample, trying multiple layouts/namings.
# ---------------------------------------------------------------------------
find_hostile_pair() {
  local base="$1" sample="$2"
  local r1="" r2="" c

  # Layout A: per-sample subdir (script 03 output)
  local d="${base}/${sample}"
  if [[ -d "$d" ]]; then
    local candidates=(
      "${d}/R1.clean.fq.gz"
      "${d}/R1.clean.fastq.gz"
      "${d}/R1.fq.gz"
      "${d}/R1.fastq.gz"
      "${d}/${sample}_R1.clean.fq.gz"
      "${d}/${sample}_R1.clean.fastq.gz"
      "${d}/${sample}_R1.fq.gz"
      "${d}/${sample}_R1.fastq.gz"
      "${d}/${sample}_R1.clean_1.fastq.gz"
    )
    for c in "${candidates[@]}"; do
      if [[ -f "$c" ]]; then
        r1="$c"
        r2="${r1/R1/R2}"
        if [[ -f "$r2" ]]; then
          printf '%s\t%s\n' "$r1" "$r2"
          return 0
        fi
      fi
    done
  fi

  # Layout B: flat files, several naming patterns
  local pat_r1 pat_r2
  local -a pairs=(
    "${base}/${sample}_R1.clean_1.fastq.gz|${base}/${sample}_R2.clean_2.fastq.gz"
    "${base}/${sample}_R1.clean.fastq.gz|${base}/${sample}_R2.clean.fastq.gz"
    "${base}/${sample}_R1.clean.fq.gz|${base}/${sample}_R2.clean.fq.gz"
    "${base}/${sample}_R1.fastq.gz|${base}/${sample}_R2.fastq.gz"
    "${base}/${sample}_R1.fq.gz|${base}/${sample}_R2.fq.gz"
  )
  for c in "${pairs[@]}"; do
    pat_r1="${c%%|*}"
    pat_r2="${c##*|}"
    if [[ -f "$pat_r1" && -f "$pat_r2" ]]; then
      printf '%s\t%s\n' "$pat_r1" "$pat_r2"
      return 0
    fi
  done

  return 1
}

# ---------------------------------------------------------------------------
# Read samplesheet -> per-group sample lists
# ---------------------------------------------------------------------------
declare -A GROUP_SAMPLES
while IFS=$'\t' read -r sample_id r1 r2 ward facility composite; do
  [[ "$sample_id" == "sample_id" ]] && continue
  [[ -z "${sample_id:-}"  ]] && continue
  [[ -z "${composite:-}"  ]] && continue
  GROUP_SAMPLES["$composite"]+="${sample_id} "
done < "$SAMPLESHEET"

n_groups=${#GROUP_SAMPLES[@]}
echo "[$(date +%T)] composite groups in samplesheet: ${n_groups}"
if [[ "$n_groups" -ne 15 ]]; then
  echo "WARNING: expected 15 composite groups, found ${n_groups}" >&2
fi

# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------
SUMMARY_CSV="${OUTDIR}/bbnorm_summary.csv"
printf 'group,n_samples,total_input_reads,output_reads,pct_retained,target_depth,min_depth,output_file\n' > "$SUMMARY_CSV"

for group in $(printf '%s\n' "${!GROUP_SAMPLES[@]}" | sort); do
  out_fq="${OUTDIR}/${group}.fastq.gz"
  log_file="${LOG_DIR}/${group}.bbnorm.log"
  pooled_r1="${POOL_DIR}/${group}_R1.fastq.gz"
  pooled_r2="${POOL_DIR}/${group}_R2.fastq.gz"

  echo "================================================================"
  echo "[$(date +%F' '%T)] Group: ${group}"

  if [[ -s "$out_fq" ]]; then
    echo "[SKIP] ${out_fq} exists"
    continue
  fi

  r1_files=()
  r2_files=()
  n_samples=0
  for sample in ${GROUP_SAMPLES[$group]}; do
    pair="$(find_hostile_pair "$HOSTILE_DIR" "$sample" || true)"
    if [[ -z "$pair" ]]; then
      echo "WARNING: no R1/R2 pair found for sample $sample in $HOSTILE_DIR" >&2
      continue
    fi
    rr1="$(printf '%s' "$pair" | cut -f1)"
    rr2="$(printf '%s' "$pair" | cut -f2)"
    r1_files+=("$rr1")
    r2_files+=("$rr2")
    n_samples=$((n_samples+1))

    # Emit provenance row for this sample
    nr1=$(( $(zcat "$rr1" | wc -l) / 4 ))
    nr2=$(( $(zcat "$rr2" | wc -l) / 4 ))
    printf '%s\t%s\t%s\t%d\t%d\t%s\t%s\n' \
      "$group" "$sample" "${SRA_ID[$sample]:-NA}" "$nr1" "$nr2" "$rr1" "$rr2" >> "$COMP_CSV"
  done

  if [[ "$n_samples" -eq 0 ]]; then
    echo "ERROR: no valid samples for group ${group}; skipping" >&2
    continue
  fi

  echo "[$(date +%T)] Pooling ${n_samples} samples"
  cat "${r1_files[@]}" > "$pooled_r1"
  cat "${r2_files[@]}" > "$pooled_r2"

  n_r1=$(( $(zcat "$pooled_r1" | wc -l) / 4 ))
  n_r2=$(( $(zcat "$pooled_r2" | wc -l) / 4 ))
  total_reads=$(( n_r1 + n_r2 ))

  echo "[$(date +%T)] BBnorm: target=${TARGET_DEPTH} min=${MIN_DEPTH} passes=${PASSES} threads=${THREADS}"
  "$BBNORM_BIN" \
    -Xmx"${JAVA_MEM}" \
    threads="${THREADS}" \
    in="${pooled_r1}" \
    in2="${pooled_r2}" \
    out="${out_fq}" \
    target="${TARGET_DEPTH}" \
    min="${MIN_DEPTH}" \
    passes="${PASSES}" \
    tossbadreads=t \
    overwrite=t \
    2>&1 | tee "$log_file"

  out_reads=$(( $(zcat "$out_fq" | wc -l) / 8 ))
  pct=$(awk -v o="$out_reads" -v i="$total_reads" 'BEGIN{printf "%.2f", (i>0?100*o/i:0)}')

  printf '%s,%d,%d,%d,%s,%d,%d,%s\n' \
    "$group" "$n_samples" "$total_reads" "$out_reads" "$pct" \
    "$TARGET_DEPTH" "$MIN_DEPTH" "$out_fq" >> "$SUMMARY_CSV"

  rm -f "$pooled_r1" "$pooled_r2"

  echo "[$(date +%T)] Done ${group}: ${out_reads} reads (${pct}% of input)"
done

echo ""
echo "================================================================"
echo "Summary       : ${SUMMARY_CSV}"
echo "Provenance    : ${COMP_CSV}"
echo "Normalized FQ : ${OUTDIR}/*.fastq.gz"
echo ""
echo "=== bbnorm_summary.csv ==="
column -t -s, "$SUMMARY_CSV" 2>/dev/null || cat "$SUMMARY_CSV"
echo ""
echo "=== group_composition.tsv (first 5 rows) ==="
head -5 "$COMP_CSV"
echo ""
echo "=== Rows in group_composition.tsv ==="
awk 'NR>1 { n++ } END { print n+0 }' "$COMP_CSV"
