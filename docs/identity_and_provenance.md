# Sample identity and provenance

## BioProject / BioSample / SRA

| Field | Value |
|---|---|
| BioProject accession | **PRJNA1516873** |
| BioProject title | Metagenome sequences of hospital wastewater samples to decipher the bacterial communities, resistome, virulome, and mobilome in Addis Ababa, Ethiopia |
| BioProject status | To be released (embargoed) |
| Release date | 2028-09-30 |
| Deposited BioSamples | **71** |
| Deposited SRAs | **71** |
| SRR accession range | SRR40304326 – SRR40304397 (excluding withdrawn SRR40304328) |
| Samples analyzed in this repository | **71** (identical to deposited set) |

See `config/sra_mapping.tsv` for the full sample ↔ SRR mapping and
`docs/sample_manifest.md` for the human-readable manifest.

## Three identifier systems

| ID system | Example | Where it appears |
|---|---|---|
| Working ID | `WW01` | Raw FASTQ (`WW01_S97_R1.fastq.gz`), per-sample intermediate files, pipeline scripting |
| SRA ID | `EPHI-HWM-01` | SRA/BioSample submission, `config/sra_mapping.tsv` |
| Composite group | `Laboratory_TASH` | 15 ward × facility co-assemblies; MEGAHIT/Kraken2/AMR++ output naming |

Conversion is 1:1: `WWxx ↔ EPHI-HWM-xx` for all 71 samples, verified
against BioProject PRJNA1516873.

## Caveat: NCBI "Library ID" ≠ "Sample name"

In the public BioProject table, the `Library ID` column shows a different
number from the `Sample name` for many SRRs (e.g., SRR40304360 has Library
ID `EPHI-HWM-043` but Sample name and file names are `EPHI-HWM-45`).
**The `Sample name` and file names are always correct and match each
other** — treat them as authoritative. Do not rely on `Library ID` for
sample identity.

## Which ID appears where

- **Raw and intermediate files** (fastp, hostile): working ID (`WW01_*.fastq.gz`)
- **Co-assembly, AMRFinderPlus, Kraken2, QUAST**: group name only (`Laboratory_TASH.*`)
- **AMR++ per-sample matrices** (script 12): working ID as column names
- **Manuscript tables and SRA accession lists**: SRA ID (`EPHI-HWM-xx`),
  SRR accession (`SRR403043xx`)

## Sample exclusions (9 total)

Originally 80 wastewater samples were sequenced. Nine samples were excluded
from the final deposited and analyzed set:

| Sample | SRA ID | SRR | Status |
|---|---|---|---|
| WW40 | — | — | Never deposited |
| WW41 | — | — | Never deposited |
| WW46 | — | — | Never deposited |
| WW47 | — | — | Never deposited |
| WW73 | — | — | Never deposited |
| WW74 | — | — | Never deposited |
| WW75 | — | — | Never deposited |
| WW79 | — | — | Never deposited |
| WW80 | EPHI-HWM-80 | SRR40304328 | **Withdrawn** from PRJNA1516873 |

Final set: **71 samples** deposited and analyzed.

## Group composition

15 groups = 5 wards × 3 facilities:

- Wards: Laboratory, Surgery, Pediatric, Mixed, Gynecology
- Facilities: TASH, Menelik_IIH, TBGH

Group membership is defined in `config/samplesheet.tsv` (column 6 = `composite_group`)
and captured in `results/04_bbnorm/group_composition.tsv` after script 04 runs.
See `docs/sample_manifest.md` for the full 71-sample manifest with group assignments.
