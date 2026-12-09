# Ferlab-Ste-Justine/seq-data-validation: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

### `Added`

- [#32](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/32) Add test profile.
- [#33](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/33) Run the pipeline nf-test in CI on the S3 test dataset, with Docker under Nextflow 24.10.2, 25.10.4 and latest, and add its snapshot.
- [#35](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/35) Add `scripts/run-test-suite.sh` (local checks mirroring CI) and `scripts/run-smoke-tests.sh` (manual runs on the S3 test dataset).
- [#36](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/36) BIOINFO-255 Add tests: a pipeline test with decimal sample IDs (`tests/decimal_ids.nf.test`) checking IDs in folders, file names, manifest, VCF samples and BAM/CRAM read groups (reads per read group unchanged), and `PARSER_PARSEBAM` module tests for read group renaming edge cases. CI also runs local module tests tagged `ci`.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Add tests for the local modules and subworkflows whose tests were missing or out of date: `PARSER_PARSEVCF`, `PICARD_VALIDATESAMFILE`, `RENAME_FASTQ`, `SAMTOOLS_QUICKCHECK`, `SAMTOOLS_REHEADER`, `SAMTOOLS_RENAMERG`, `SEQFU_CHECK`, `BAM_ID_REPAIR` and `VCF_ID_REPAIR`. Also add a pipeline test that runs the whole pipeline with `-stub` (`tests/stub.nf.test`), and one for a sample with only "other" files (`tests/other_files_only.nf.test`).
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Add the CI pieces the fleet's other pipelines (CNV, SNV, QC) have: `ci-full-run.yml` (pipeline run on the test profile), `ci-pr-title-lint.yml`, the `copy-test-data` action, and the editorconfig check in pre-commit.

### `Changed`

- [#32](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/32) Better way to validate file suffix.
- [#33](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/33) Stop publishing the intermediate `PARSER_*` header files.
- [#36](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/36) BIOINFO-255 Replace the old sample ID in every read group of a BAM/CRAM, in the header and in the `RG:Z` tag of each read, instead of assigning all reads to the first read group (`SAMTOOLS_ADDREPLACERG` replaced by the new `SAMTOOLS_RENAMERG` module). The old ID is only replaced when not attached to other letters or digits (e.g. old ID `1` no longer alters lane `L001`).
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Use the same GitHub Actions files as the fleet's other pipelines, before they move to `nf-pipeline-ci`: actions pinned by SHA, Java 17 for nf-test, 2 test shards, Nextflow 24.10.5, 25.10.4 and latest-everything, and the full test suite on releases and manual runs. CI runs every nf-test test again, without the `pipeline,ci` tag filter.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Require Nextflow `>=24.10.5, <26.0.0`, like the fleet's other pipelines (was `>=24.10.2`).
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Lint with nf-core tools 4.1.0 (`nf_core_version` in `.nf-core.yml`, was 3.3.2), like the fleet's other pipelines. The template files are not synced to 4.1.0.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Remove the unused `BCFTOOLS_HEAD` and `SAMTOOLS_SAMPLES` modules, and `.github/.dockstore.yml`. Update the nf-test plugins to nft-utils 1.0.0 and nft-bam 0.7.0.
- [#38](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/38) BIOINFO-264 With `--replace_sample_id`, a CRAM whose read group IDs hold the old sample ID now only gets a new header (`SAMTOOLS_REHEADER`), instead of having every read rewritten (`SAMTOOLS_RENAMERG`, now for BAM files only). CRAM stores the read group of each read as an index into the header's `@RG` lines, so the reads follow the renamed read groups. This is much faster, and the CRAM no longer needs 3x its size in storage. Output CRAMs keep the CRAM version of the input (a CRAM 3.1 was converted to 3.0).
- [#38](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/38) BIOINFO-264 Update Picard to 3.5.0 (htsjdk 5.0.0) in `PICARD_VALIDATESAMFILE`.

### `Fixed`

- [#32](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/32) Fixes to schema to allow .fa as extension, fix staging of reference file in addreplacereadgroup module, added more filetypes to input schema.
- [#35](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/35) Accept integers for `participant` and `sample` in the input samplesheet, and for `oldID` and `newID` in the ID mapping file. Also accept decimal numbers for `participant` (e.g. `12345.10`), like the quality-control pipeline; IDs that nf-schema would alter (leading zeros before a decimal point, scientific notation) are rejected with an error.
- [#35](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/35) Fix `PARSE_DRAGEN` stub to produce the same outputs as the script (renamed files, log and file manifest).
- [#35](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/35) Fix `file_type` column name in example samplesheet `assets/samplesheet.csv`.
- [#35](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/35) Pin nf-test CI jobs to `ubuntu-24.04`: `ubuntu-latest` now defaults to Java 25, which nf-test 0.9.2 does not support.
- [#36](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/36) BIOINFO-255 Keep the exact text of `participant`, `sample`, `oldID` and `newID` when they look like numbers: decimal IDs with leading or trailing zeros (e.g. `0100.1`, `0200.10`) are now accepted and kept as written in file names, headers and manifests, instead of being rejected.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 With `--replace_sample_id`, the manifest step no longer fails for a sample whose samplesheet rows are all "other" files (TSV, JSON, ...).
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Replace the old sample ID in DRAGEN `##cmdline` VCF header lines too. Paths in command-line header lines are cut to file names without dropping the `##key=` or `--option=` before them.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 Fix `-stub` runs: add a stub to `RENAME_FASTQ`, and fix the stubs of `SAMTOOLS_QUICKCHECK`, `WRITE_MANIFEST`, `COMBINE_MANIFESTS` and `PARSER_PARSEVCF`.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 The software versions report (`pipeline_info/seq-data-validation_software_mqc_versions.yml` and MultiQC) lists the nf-core modules again: `SAMTOOLS_INDEX`, `BCFTOOLS_REHEADER` and `FQ_LINT` were missing.
- [#37](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/37) BIOINFO-262 `SAMTOOLS_RENAMERG` could fail now and then on CRAM files (`Reference file given, but ref ... not present`): its two `samtools view` commands each built the reference index at the same time when no `.fai` was next to the FASTA. The index is now built once before them.
- [#38](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/38) BIOINFO-264 `PICARD_VALIDATESAMFILE` failed on CRAM 3.1 files (`CRAM version 3.1 is not supported`), which DRAGEN writes when run with `--cram-version 3.1`. Picard 3.5.0 reads them.

## v1.1.1 - [13/03/26]

- [#28](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/28) Allow Nextflow versions ≥24.10

## v1.1.0 - [28/01/26]

### `Added`

- [#24](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/24) Added optional `bool` param `--path_in_manifest` to specify if manifest should contain full path to files or just filenames. Added new output `manifest.tsv` of entire run. Added more logging.

### `Changed`

- [#24](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/24) Added sample_id to manifest output columns. Changed manifest colnames to match colnames in CQDG manifest. Output filenames will always contain sample_id even if input name does not. File integrity report will now contain full output path to files.

### `Fixed`

- [#23](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/23) Fixed errors when input is an unsorted bam.

- [#22](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/22) Add unique file_id to each entry in the samplesheet to avoid metadata conflicts when a same sample has multiple files of the same type.

- [#21](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/21) Fix validate that all samples in the samplesheet are present in the id_mapping file when replacing sample IDs.

- [#20](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/20) Fix parsing error when VCF has no GTs/sampleID.

## v1.0.0 - [18/12/25]

### `Added`

- [#17](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/17) Output log files for sample ID replacement modules

- [#15](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/15) Workflow and modules to output file manifest

- [#12](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/12) Add support for parsing additional file formats in the parse_dragen module

- [#11](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/11) Add modules to compute md5sum for renamed fastq and repaired bam/cram files

- [#10](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/10) Add modules and workflows to replace sampleID in vcf and bam/cram and rename fastq files

### `Fixed`

- [#13](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/13) Fix bug in parse_bam_header

### `Dependencies`

- [#12](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/12) Input schema modified to accept multiple files for the parse_dragen module

## v0.1.0

### `Added`

- [#8](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/6) Main workflow and generation of JSON report

- [#6](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/6) VCF/GVCF validation workflow

- [#4](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/4) BAM/CRAM validation workflow

- [#3](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/3) FASTQ validation workflow

### `Fixed`

### `Dependencies`

- [#9](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/9) Update documentation

- [#7](https://github.com/Ferlab-Ste-Justine/seq-data-validation/pull/7) Updated samplesheet and parsing

### `Deprecated`
