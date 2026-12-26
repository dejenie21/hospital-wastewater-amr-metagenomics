#!/usr/bin/env bash
# Generate config/samplesheet.tsv and config/sra_mapping.tsv
# for the 71 SRA-submitted samples of the hospital wastewater study.
set -euo pipefail

FASTQ_DIR="/media/ephi-4/DATADRIVE11/Baye/fastq"
OUT_SHEET="config/samplesheet.tsv"
OUT_SRA="config/sra_mapping.tsv"
mkdir -p config

# Mapping: sample_id  group_label  sra_id  s_num
# (space-separated here; script converts to tabs on output)
MAPPING=$(cat <<'MAP'
WW01 TASH_Lab EPHI-HWM-01 S97
WW02 TASH_Lab EPHI-HWM-02 S98
WW03 TASH_Lab EPHI-HWM-03 S99
WW04 TASH_Lab EPHI-HWM-04 S100
WW05 TASH_Lab EPHI-HWM-05 S101
WW06 TASH_Lab EPHI-HWM-06 S102
WW07 TASH_Surgery EPHI-HWM-07 S103
WW08 TASH_Surgery EPHI-HWM-08 S104
WW09 TASH_Surgery EPHI-HWM-09 S105
WW10 TASH_Surgery EPHI-HWM-10 S106
WW11 TASH_Surgery EPHI-HWM-11 S107
WW12 TASH_Surgery EPHI-HWM-12 S108
WW13 TASH_Pediatric EPHI-HWM-13 S109
WW14 TASH_Pediatric EPHI-HWM-14 S110
WW15 TASH_Pediatric EPHI-HWM-15 S111
WW16 TASH_Pediatric EPHI-HWM-16 S112
WW17 TASH_Pediatric EPHI-HWM-17 S113
WW18 TASH_Pediatric EPHI-HWM-18 S114
WW19 TASH_Mixed EPHI-HWM-19 S115
WW20 TASH_Mixed EPHI-HWM-20 S116
WW21 TASH_Mixed EPHI-HWM-21 S234
WW22 TASH_Mixed EPHI-HWM-22 S235
WW23 TASH_Mixed EPHI-HWM-23 S236
WW24 TASH_Gynecology EPHI-HWM-24 S237
WW25 TASH_Gynecology EPHI-HWM-25 S238
WW26 TASH_Gynecology EPHI-HWM-26 S239
WW27 TASH_Gynecology EPHI-HWM-27 S240
WW28 TASH_Gynecology EPHI-HWM-28 S241
WW29 TASH_Mixed EPHI-HWM-29 S242
WW30 TASH_Mixed EPHI-HWM-30 S243
WW31 Menelik_Lab EPHI-HWM-31 S244
WW32 Menelik_Lab EPHI-HWM-32 S245
WW33 Menelik_Lab EPHI-HWM-33 S246
WW34 Menelik_Lab EPHI-HWM-34 S247
WW35 Menelik_Lab EPHI-HWM-35 S248
WW36 Menelik_Surgery EPHI-HWM-36 S249
WW37 Menelik_Surgery EPHI-HWM-37 S250
WW38 Menelik_Surgery EPHI-HWM-38 S251
WW39 Menelik_Surgery EPHI-HWM-39 S252
WW42 Menelik_Pediatric EPHI-HWM-42 S89
WW43 Menelik_Pediatric EPHI-HWM-43 S90
WW44 Menelik_Pediatric EPHI-HWM-44 S91
WW45 Menelik_Pediatric EPHI-HWM-45 S92
WW48 Menelik_Mixed EPHI-HWM-48 S95
WW49 Menelik_Mixed EPHI-HWM-49 S96
WW50 Menelik_Mixed EPHI-HWM-50 S97
WW51 Menelik_Gynecology EPHI-HWM-51 S98
WW52 Menelik_Gynecology EPHI-HWM-52 S99
WW53 Menelik_Gynecology EPHI-HWM-53 S100
WW54 Menelik_Gynecology EPHI-HWM-54 S101
WW55 Menelik_Gynecology EPHI-HWM-55 S102
WW56 Menelik_Gynecology EPHI-HWM-56 S103
WW57 TBGH_Lab EPHI-HWM-57 S104
WW58 TBGH_Lab EPHI-HWM-58 S105
WW59 TBGH_Lab EPHI-HWM-59 S106
WW60 TBGH_Lab EPHI-HWM-60 S107
WW61 TBGH_Pediatric EPHI-HWM-61 S108
WW62 TBGH_Pediatric EPHI-HWM-62 S109
WW63 TBGH_Pediatric EPHI-HWM-63 S110
WW64 TBGH_Pediatric EPHI-HWM-64 S111
WW65 TBGH_Gynecology EPHI-HWM-65 S112
WW66 TBGH_Gynecology EPHI-HWM-66 S113
WW67 TBGH_Gynecology EPHI-HWM-67 S114
WW68 TBGH_Gynecology EPHI-HWM-68 S115
WW69 TBGH_Surgery EPHI-HWM-69 S116
WW70 TBGH_Surgery EPHI-HWM-70 S117
WW71 TBGH_Surgery EPHI-HWM-71 S118
WW72 TBGH_Surgery EPHI-HWM-72 S119
WW76 TBGH_Mixed EPHI-HWM-76 S123
WW77 TBGH_Mixed EPHI-HWM-77 S124
WW78 TBGH_Mixed EPHI-HWM-78 S125
MAP
)

printf 'sample_id\tR1\tR2\tward\tfacility\tcomposite_group\n' > "$OUT_SHEET"
printf 'sample_id\tsra_id\tsra_r1_filename\tsra_r2_filename\n'      > "$OUT_SRA"

n=0
while read -r sample group sra s_num; do
  facility_raw="${group%%_*}"
  ward_raw="${group#*_}"

  case "$facility_raw" in
    TASH)    facility="TASH" ;;
    Menelik) facility="Menelik_IIH" ;;
    TBGH)    facility="TBGH" ;;
    *) echo "ERROR: unknown facility '$facility_raw' for $sample" >&2; exit 1 ;;
  esac

  case "$ward_raw" in
    Lab)        ward="Laboratory" ;;
    Surgery)    ward="Surgery" ;;
    Pediatric)  ward="Pediatric" ;;
    Mixed)      ward="Mixed" ;;
    Gynecology) ward="Gynecology" ;;
    *) echo "ERROR: unknown ward '$ward_raw' for $sample" >&2; exit 1 ;;
  esac

  composite="${ward}_${facility}"
  r1="${FASTQ_DIR}/${sample}_${s_num}_R1.fastq.gz"
  r2="${FASTQ_DIR}/${sample}_${s_num}_R2.fastq.gz"

  printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$sample" "$r1" "$r2" "$ward" "$facility" "$composite" >> "$OUT_SHEET"
  printf '%s\t%s\t%s\t%s\n' \
    "$sample" "$sra" "${sra}_R1.fastq.gz" "${sra}_R2.fastq.gz" >> "$OUT_SRA"

  n=$((n+1))
done <<< "$MAPPING"

echo "Generated $OUT_SHEET and $OUT_SRA with $n samples"
