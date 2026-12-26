# Database and software versions

## Software (pinned conda envs in `envs/`)

| Tool | Version | Env / Location |
|---|---|---|
| FastQC | v0.11.9 | `envs/qc.yaml` |
| MultiQC | v1.12 | `envs/qc.yaml` |
| fastp | v0.20.1 | `envs/qc.yaml` |
| hostile | v2.0.2 | `envs/hostile.yaml` |
| Bowtie2 | 2.5.4 | `envs/hostile.yaml` |
| BBTools | v39.01 | standalone at `/media/ephi-4/DATADRIVE11/Baye/bbmap/` (see `envs/bbtools.yaml`) |
| MEGAHIT | v1.2.9 | `envs/megahit.yaml` |
| QUAST | v5.3.0 | `envs/quast.yaml` |
| AMRFinderPlus | v4.2.7 | `envs/amrfinderplus.yaml` |
| Kraken2 | v2.1.3 | `envs/kraken2.yaml` |
| Nextflow | v25.10.4 | `envs/amrplusplus_nextflow.yaml` |
| AMR++ | v3 | `envs/amrplusplus_nextflow.yaml` |
| Python | v3.9 | `envs/python_analysis.yaml` |

## Reference databases (not committed; paths on HP workstation)

| Database | Version | Location |
|---|---|---|
| Human T2T-CHM13 | — | hostile index |
| HLA | — | hostile index |
| Argos | — | hostile index |
| viral-202401 / phage-202401 | 2024-01 | hostile index |
| AMRFinderPlus DB | 2026-03-24.1 | `/home/ephi-4/miniforge3/envs/amrfinder/share/amrfinderplus/data/2026-03-24.1` |
| Kraken2 standard | k2_standard_08gb_20251007 | `<FILL IN>` |
| Kraken2 PlusPF_8 | PlusPF_8 | `<FILL IN>` |
| MEGARes | v3.00 | `<FILL IN>` |

## Notes on version differences vs `docs/methods.md`

- `docs/methods.md` records MultiQC v1.12. The original analysis on the HP workstation
  used MultiQC v1.35 (from the `base` miniforge3 environment). For reproducibility, a
  dedicated `qc` environment with pinned v1.12 is provided in `envs/qc.yaml`.
  Outputs are functionally equivalent.
- fastqc and fastp are also installed system-wide at `/usr/bin/`. A pinned `qc`
  environment is provided for portability.
