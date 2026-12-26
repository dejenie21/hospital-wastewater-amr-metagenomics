
# Hospital Wastewater AMR Metagenomics

> A reproducible shotgun metagenomics workflow for profiling antimicrobial resistance, virulence, mobile genetic elements, and bacterial communities in hospital wastewater.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Python 3.9+](https://img.shields.io/badge/Python-3.9%2B-blue.svg)](https://www.python.org/)
[![Nextflow](https://img.shields.io/badge/Nextflow-25.10.4-23aa62.svg)](https://www.nextflow.io/)
[![Bash](https://img.shields.io/badge/Shell-Bash-4eaa25.svg)](https://www.gnu.org/software/bash/)
[![Status](https://img.shields.io/badge/Status-Active-brightgreen.svg)](#)

---

## Study overview

This repository contains the complete, reproducible bioinformatics workflow for a shotgun metagenomic study of hospital wastewater from three hospitals in Addis Ababa, Ethiopia:

- **TASH** — Tikur Anbessa Specialized Hospital
- **Menelik II Hospital** - Menelik II Comprehensive Specialized Hospital
- **TBGH** — Tirunesh Beijing General Hospital

**Samples:** 71 metagenomes deposited to SRA under BioProject PRJNA1516873 and analyzed here, paired-end Illumina NovaSeq (2 × 75 bp).

**Grouping:** Samples were were pooled into 15 composite metagenomic groups - into **15 biologically relevant co-assembly groups** by hospital × ward:

| Ward | TASH | Menelik II | TBGH |
|---|---|---|---|
| Laboratory | ✅ | ✅ | ✅ |
| Surgery | ✅ | ✅ | ✅ |
| Pediatric | ✅ | ✅ | ✅ |
| Mixed | ✅ | ✅ | ✅ |
| Gynecology | ✅ | ✅ | ✅ |

**Objectives:**

1. Compare bacterial community composition across hospitals and wards.
2. Determine abundance and diversity of antimicrobial resistance genes (ARGs) and resistance classes.
3. Identify virulence genes in hospital wastewater metagenomes.
4. Detect plasmid-associated contigs and characterize plasmid-linked ARGs.
5. Identify mobile genetic elements (MGEs) associated with ARG dissemination.
6. Identify sample groups with elevated AMR transmission potential via AMG–MGE co-localization.

---

## Pipeline overview

Two complementary tracks are run on the same preprocessed reads.

> **Status:** scripts **01-06** are included here. Downstream steps **07-12** (AMRFinderPlus, Kraken2 host assignment, integration, visualization, AMR++) are described in `docs/methods.md` and will be added in a follow-up release.

### A. Assembly-based track (contig-level AMR + host assignment)

| Step | Script | Tool | Purpose |
|---|---|---|---|
| 1 | `scripts/01_qc_fastqc_multiqc.sh` | FastQC v0.11.9, MultiQC v1.12 | Raw read QC |
| 2 | `scripts/02_fastp_trim.sh` | fastp v0.20.1 | Adapter trim, quality filter, poly-G trim, correction |
| 3 | `scripts/03_hostile_deplete.sh` | hostile v2.0.2 (Bowtie2) | Human + contaminant depletion |
| 4 | `scripts/04_group_and_bbnorm.sh` | BBTools v39.01 (BBnorm) | Group to 15 composites, normalize to 100× |
| 5 | `scripts/05_megahit_assemble.sh` | MEGAHIT v1.2.9 | Co-assembly (k 21–71, step 10) |
| 6 | `scripts/06_quast_assess.sh` | QUAST v5.3.0 | Assembly metrics |
| 7 | `scripts/07_amrfinderplus.sh` | AMRFinderPlus v4.2.7 | AMR gene + point mutation detection |
| 8 | `scripts/08_extract_amr_contigs.py` | Python v3.9 | Extract carbapenem / Gram-scope contigs |
| 9 | `scripts/09_kraken2_classify_contigs.sh` | Kraken2 v2.1.3 | Taxonomic host assignment |
| 10 | `scripts/10_integrate_amr_taxonomy.py` | Python v3.9 | Join AMR + taxonomy tables |
| 11 | `scripts/11_stats_and_figures.py` | Python v3.9 | Stats, clustering, networks, figures |

### B. Read-based track (resistome + taxonomy)

| Step | Script | Tool | Purpose |
|---|---|---|---|
| 12 | `scripts/12_run_amrplusplus.sh` | AMR++ v3 (Nextflow v25.10.4) | MEGARes v3.00 alignment, SNP confirmation, dedup, Kraken2 PlusPF_8 |

---

## Repository layout

```
hospital-wastewater-amr-metagenomics/
|-- README.md
|-- LICENSE
|-- .gitignore
|-- docs/
|   |-- methods.md                    # Full methods text
|   |-- database_versions.md          # Pinned tool + DB versions
|   |-- identity_and_provenance.md    # WWxx / SRA / group mapping
|   `-- sample_manifest.md            # 71-sample manifest table
|-- config/
|   `-- sra_mapping.tsv               # sample_id -> SRA ID -> SRR -> BioProject
|-- envs/                             # Pinned conda environment YAMLs
|-- scripts/
|   |-- 01_qc_fastqc_multiqc.sh
|   |-- 02_fastp_trim.sh
|   |-- 03_hostile_deplete.sh
|   |-- 04_group_and_bbnorm.sh
|   |-- 05_megahit_assemble.sh
|   |-- 06_quast_assess.sh
|   `-- utils/
|       `-- make_samplesheet.sh
|-- examples/                         # placeholder (.gitkeep)
|-- logs/                             # runtime logs (.gitkeep)
|-- nextflow/amrplusplus/             # placeholder for AMR++ config (.gitkeep)
`-- workflows/                        # placeholder for orchestrators (.gitkeep)
```

`config/samplesheet.tsv` is **not** committed (machine-specific absolute paths).
Regenerate it locally with `scripts/utils/make_samplesheet.sh`.

## Quick start

    git clone https://github.com/dejenie21/hospital-wastewater-amr-metagenomics.git
    cd hospital-wastewater-amr-metagenomics

    # Create the QC environment (only env needed to start)
    conda env create -f envs/qc.yaml

    # Copy the example samplesheet and edit paths
    cp config/samplesheet.example.tsv config/samplesheet.tsv
    nano config/samplesheet.tsv

    # Run stages in order (01 through 06)
    bash scripts/01_qc_fastqc_multiqc.sh -s config/samplesheet.tsv
    bash scripts/02_fastp_trim.sh       -s config/samplesheet.tsv
    bash scripts/03_hostile_deplete.sh  -s config/samplesheet.tsv -i /path/to/hostile_index
    bash scripts/04_group_and_bbnorm.sh -s config/samplesheet.tsv -i /path/to/dehosted_fastq
    bash scripts/05_megahit_assemble.sh -i results/04_bbnorm -o results/05_megahit -t 32
    bash scripts/06_quast_assess.sh     -i results/05_megahit -o results/06_quast -t 32

Stage-by-stage parameters, tool versions, and reference databases are documented in
[docs/methods.md](docs/methods.md) and [docs/database_versions.md](docs/database_versions.md).

## Software and database versions

All versions are pinned. See [docs/database_versions.md](docs/database_versions.md) for details.

**Software (conda envs in `envs/`):**
FastQC v0.11.9 · MultiQC v1.12 · fastp v0.20.1 · hostile v2.0.2 · Bowtie2 2.5.4 · BBTools v39.01 ·
MEGAHIT v1.2.9 · QUAST v5.3.0 · AMRFinderPlus v4.2.7 (DB 2026-03-24.1) · Kraken2 v2.1.3 ·
Nextflow v25.10.4 · AMR++ v3 · MEGARes v3.00 · Python v3.9

**Reference databases (not committed; paths on the analysis workstation):**
Human T2T-CHM13 · HLA · Argos · viral-202401 · phage-202401 ·
AMRFinderPlus DB 2026-03-24.1 · Kraken2 standard + PlusPF_8 · MEGARes v3.00

## Data availability

**BioProject:** [PRJNA1516873](https://www.ncbi.nlm.nih.gov/bioproject/PRJNA1516873) — 71 BioSamples, 71 SRAs (SRR40304326–SRR40304397; SRR40304328 withdrawn). Release date: 2028-09-30 (embargoed).

- Raw FASTQ, BAM, assemblies, and reference databases are **not** committed to this repository.
- Reference database versions and download notes: see `docs/database_versions.md`.
- Sample manifest (71 samples, SRA IDs, SRR accessions, groups): see `docs/sample_manifest.md`.
- Sample identity mapping (WWxx ↔ EPHI-HWM-xx ↔ SRR): see `docs/identity_and_provenance.md`.
- Custom scripts for integration, statistics, and figures are in this repository.
- MEGAHIT assemblies, AMRFinderPlus results, and integrated taxonomic–AMR datasets are available from the corresponding author upon reasonable request.
