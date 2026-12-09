# Development journal

Known issues and notes to follow up on.

## 2026-11-25 – Manifest generation may crash for samples with only "other" files

**Status:** Fixed in BIOINFO-262. Confirmed first: `tests/other_files_only.nf.test` (sample S002 with only a TSV and a JSON) failed on the old code with the error below, and passes with the fix. The fix: the join result is padded to `[meta, [], [], [], others_manifest]`, `GENERATE_MANIFEST` skips `WRITE_MANIFEST` for such samples, and `COMBINE_MANIFESTS` accepts a missing FASTQ/BAM/VCF manifest (it keeps the header of the "other files" manifest). Found while working on BIOINFO-252.

**Where:** `workflows/seq_data_validation.nf`, MANIFEST section (`ch_manifest_input` → `GENERATE_MANIFEST`).

**What:** `ch_manifest_input` is built by grouping the FASTQ/BAM/VCF files per sample, then running `.join(ch_others_manifest, remainder: true)` with the `PARSE_DRAGEN` manifests. When a sample has no FASTQ/BAM/VCF entry, the join emits `[meta, null, others_manifest]` (3 elements) instead of `[meta, types, files1, files2, others_manifest]` (5 elements). `GENERATE_MANIFEST` destructures 5 elements, so the pipeline fails with:

```
Invalid method invocation `doCall` with arguments: [[id:456, ...], null, .../file_manifest.tsv]
```

**Seen when:** a `-stub` run aborted early (unrelated error) so the BAM/VCF manifest entries never arrived, while `PARSE_DRAGEN` had already emitted its manifest. The same shape should occur in a normal run for a sample whose samplesheet rows are all "other" file types (CSV, JSON, metrics, …) with `--replace_sample_id`.

**To confirm:** run with `--replace_sample_id` and a samplesheet where one sample only has "other" files (e.g. a single CSV row).

**Possible fix:** after the join, pad missing values, e.g.
`.map { meta, types, files1, files2, others -> ... }` handling the 3-element case, or emit `[meta, [], [], [], others]` for samples with no genomic files. `WRITE_MANIFEST` would also need to accept an empty file list (or be skipped) for those samples.

## 2026-11-26 – Local module/subworkflow nf-tests are out of date

**Status:** Fixed in BIOINFO-262. Every local module and subworkflow test now passes, on data of the right type (`data-test/`, or small files in `tests/fixtures/` and in each module's `tests/`). CI runs all tests again, without a tag filter, like the fleet's other pipelines, and `scripts/run-test-suite.sh` step 5 runs the whole suite. Module tests set `outdir = "$outputDir"`: with the test profile's `outdir = "results"`, they used to publish into the repo's `results/`, which `tests/default.nf.test` then picked up. Found while working on BIOINFO-252.

**Context (before the fix):** `scripts/run-test-suite.sh` step 5 runs `nf-test test --profile +docker`, i.e. **every** `.nf.test` in the repo. CI (`.github/workflows/nf-test.yml` → `.github/actions/nf-test/action.yml`) runs `nf-test test --tag pipeline,ci --changed-since HEAD^`, so it only runs tests tagged `pipeline` (`tests/*.nf.test`) or `ci` that relate to the files a PR touches. Since BIOINFO-255, `modules/local/header_parser/parsebam/tests/main.nf.test` is up to date and tagged `ci`; tag other local module tests `ci` once they are fixed. The other tests under `modules/local/**/tests/` and `subworkflows/local/**/tests/` never run in CI, and most haven't been updated since Nov–Dec 2025 while their modules kept changing. Locally, step 5 therefore fails on tests unrelated to the current branch. `tests/default.nf.test` (the full-pipeline test) is the one nf-test selects with `--changed-since main` for a typical branch.

**Failing tests and causes:**

| Test                                       | Cause                                                                                                                                                                                                                                                                                                                                                              |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| ~~`modules/local/bcftools/head`~~          | Module deleted in BIOINFO-262: not used by the pipeline. Passes a `.bam` (`test.paired_end.sorted.bam`) to `bcftools head`, which needs a VCF/BCF.                                                                                                                                                                                                                 |
| ~~`modules/local/header_parser/parsevcf`~~ | Fixed in BIOINFO-262 (header-only VCF fixtures). Same: passes a `.bam` to `vcf_parse_header.py`.                                                                                                                                                                                                                                                                   |
| ~~`modules/local/header_parser/parsebam`~~ | Fixed in BIOINFO-255: rewritten with header-only SAM inputs, tagged `ci`.                                                                                                                                                                                                                                                                                          |
| ~~`modules/local/picard/validatesamfile`~~ | Fixed in BIOINFO-262. Still the nf-core template (`// TODO nf-core` comments). Gives 1 input; the process takes 4 (`[meta, bam, bai]`, `[meta2, fasta]`, `[meta3, fai]`, `[meta4, dict]`).                                                                                                                                                                         |
| ~~`modules/local/samtools/samples`~~       | Module deleted in BIOINFO-262: included in `bam_id_repair` but never called. Same as above: template test giving 1 input; the process takes 4.                                                                                                                                                                                                                     |
| ~~`modules/local/samtools/reheader`~~      | Fixed in BIOINFO-262. Input tuple is `[meta, bam]`; the process expects `[meta, input, header]`, so it fails with `Path value cannot be null`. Both the real test and the stub test fail.                                                                                                                                                                          |
| ~~`modules/local/seqfu/check`~~            | Fixed in BIOINFO-262 (uses the pipeline's `--safe-exit --deep`). `tests/nextflow.config` sets `ext.args = params.module_args` inside a `withName:` block, which current Nextflow rejects (`Unknown config attribute process.withName:SEQFU_CHECK.params.module_args`). The `test_seqfu_fail - Safe exit` test also fails with a `NullPointerException` on `get()`. |
| ~~`subworkflows/local/bam_id_repair`~~     | Fixed in BIOINFO-262. Gives no inputs; the subworkflow now takes 2 input channels.                                                                                                                                                                                                                                                                                 |
| ~~`subworkflows/local/vcf_id_repair`~~     | Fixed in BIOINFO-262. Input setup no longer matches the subworkflow (`Missing process or function map(...)`).                                                                                                                                                                                                                                                      |

**To fix:**

- Update each test to the module's current `input:` block, using real test data of the right type (e.g. a VCF from nf-core test-datasets for the VCF tools, and meta that carries the IDs the header parsers need).
- Move `module_args` in the SEQFU test config to a top-level `params {}` block (or set `ext.args` directly).
- Regenerate the snapshots (`--updateSnapshot`). The failing run created new `.snap` entries for some of these tests; review them rather than trusting them.
- Then decide whether `run-test-suite.sh` step 5 should keep running the whole suite or use `--changed-since main` to match CI.

## 2026-11-26 – `-stub` runs crash on FASTQ inputs: `RENAME_FASTQ` has no stub

**Status:** Fixed in BIOINFO-262: `RENAME_FASTQ` has a stub (the same commands as the script, which only rename the staged links). The crash comes from Nextflow 24.10.2: 24.10.5 runs the script of a process that has no stub, so the old module also passes there. The new `nextflowVersion` floor (24.10.5) rules out 24.10.2 anyway. The first full `-stub` run then found 4 more broken stubs, fixed too: `SAMTOOLS_QUICKCHECK` (wrong output name), `WRITE_MANIFEST` and `COMBINE_MANIFESTS` (unbalanced quotes), `PARSER_PARSEVCF` (undefined `$args`). `tests/stub.nf.test` now runs the whole pipeline with `-stub`, with and without `--replace_sample_id`. Found while working on BIOINFO-252.

**Where:** `modules/local/rename_fastq/main.nf`, the only local module without a `stub:` block.

**What:** Any `-stub` run whose samplesheet contains FASTQ rows fails at `RENAME_FASTQ` with:

```
Error executing process > 'FERLAB_VALIDATION:SEQ_DATA_VALIDATION:RENAME_FASTQ (1)'
Caused by:
  Cannot invoke method clone() on null object
```

Nextflow cannot resolve a stub for the process (`TaskRun.resolveStub`). Reproduced with `NXF_VER=24.10.2 nextflow run . -profile test -stub` on the unmodified `data-test/testSamplesheet.csv`, which has one FASTQ pair (P002/S002). Samplesheets without FASTQ rows are not affected. Not checked on other Nextflow versions.

**Possible fix:** add a stub that mirrors the script's renaming, e.g. loop over `fastq_files` and `touch` the renamed file names (`${meta.sample}` substituted for `${meta.old_id}`, or prefixed when the old ID is absent), so the `*fastq*` output glob matches.

## 2026-11-27 – Old sample ID left in DRAGEN `##cmdline` VCF header lines

**Status:** Fixed in BIOINFO-262 (`vcf_parse_header.py` 1.1.0). Command-line lines are matched case-insensitively (`command` or `cmdline`), and the old ID is replaced only as a whole token, like in `bam_parse_header.py`. The path regex was also fixed: it used to drop what came before a path in the same word, so `##cmdline=/opt/edico/bin/dragen` would have lost its `##cmdline=` prefix, and in the DRAGEN 4.2.7 `##DRAGENCommandLine=<ID=HashTableBuild,...>` line, `--ht-reference=/path/hg38.fa` became `hg38.fa` and `",CommandLineOptions="` was lost. Paths of a single level (`/ephemeral`) are now cut too. Found while working on BIOINFO-255.

**Where:** `modules/local/header_parser/parsevcf/resources/usr/bin/vcf_parse_header.py`, `process_header()`.

**What:** The old sample ID is only replaced in header lines matching `##.*Command.*` (case-sensitive), and DRAGEN writes its command line as `##cmdline=...`. Those lines pass through unchanged, so the old ID stays in the output (e.g. `--output-directory /output/NA21119 --output-file-prefix NA21119 --bam-input /mount/bams/NA21119.bam`), along with full internal paths. Seen in 2 of the 7 test VCFs (DRAGEN 3.7.6 `*.sv.vcf.gz` and `candidateSV.*.vcf.gz`), with standard and decimal IDs alike.

**Possible fix:** match command-line header lines case-insensitively (`##.*(command|cmdline).*`, `re.IGNORECASE`), or replace the old ID in every `##` meta line. The BAM header script (`bam_parse_header.py`) now matches the old ID only when not attached to other letters or digits; using the same rule here would avoid altering unrelated text with short numeric IDs.

## 2026-11-27 – Short numeric old IDs can alter lane numbers in `@RG` fields

**Status:** Known limitation, kept as is for now (decided while working on BIOINFO-255).

**Where:** `modules/local/header_parser/parsebam/resources/usr/bin/bam_parse_header.py`, `id_pattern()` / `process_rg_line()`.

**What:** The old sample ID is replaced in every `@RG` field (and in `@PG` lines) wherever it appears as a whole token, i.e. not attached to other letters or digits. A dot counts as a separator, so a short numeric old ID also matches dot-separated numbers that have nothing to do with the sample:

| Old ID → new ID | Before                                                    | After                                                                |
| --------------- | --------------------------------------------------------- | -------------------------------------------------------------------- |
| `1` → `S001`    | `PU:HCLTYDSXX.1.CGGCGTGA` (DRAGEN: flowcell.lane.barcode) | `PU:HCLTYDSXX.S001.CGGCGTGA`                                         |
| `1` → `S001`    | `PU:1` (lane, as in the BIOINFO-255 example)              | `PU:S001`                                                            |
| `1` → `S001`    | `ID:1_L001`, `LB:lib1`                                    | `ID:S001_L001`, `LB:lib1` (correct: `L001` and `lib1` are protected) |

Only old IDs that equal a lane, run or other dot-separated number are affected, so in practice very short numeric IDs (`1`, `2`, …). The reads stay consistent (their `RG:Z` tag is renamed to match the header), but the platform unit / lane information is altered.

**Possible fix:** stop replacing the old ID in `@RG` fields that by the SAM spec never hold a sample name: `PU`, `PL`, `PM`, `CN`, `DT`, `PI`, `FO`, `KS`, `BC`; keep replacing it in `ID`, `SM`, `LB`, `DS` and `@PG` lines. Trade-off: a lab that puts the sample name in `PU` would then keep the old ID there.

**Tests:** the `numeric old ID '1'` case in `modules/local/header_parser/parsebam/tests/main.nf.test` uses `PU:FC001.2`, which avoids this case on purpose. If fixed, add a `PU` with a `.1` lane to `tests/headers/numeric_id.sam` and assert it is unchanged.

## 2026-12-03 – Software versions report misses the nf-core modules

**Status:** Fixed in BIOINFO-262 (found while working on it), except for `MULTIQC`.

**Where:** `workflows/seq_data_validation.nf`, `softwareVersionsToYAML(topic_versions)`.

**What:** `pipeline_info/seq-data-validation_software_mqc_versions.yml` (and the MultiQC report) only lists modules that send their `versions.yml` to the `versions` topic, i.e. the local modules. The nf-core modules (`SAMTOOLS_INDEX`, `BCFTOOLS_REHEADER`, `FQ_LINT`, `MULTIQC`) emit `versions` instead; their channels are mixed into `ch_versions`, which is never used. The tool versions of those 4 modules are therefore missing from every run.

**Fix:** `softwareVersionsToYAML(ch_versions.mix(topic_versions))`. The versions snapshots of the pipeline tests now list `SAMTOOLS_INDEX`, `BCFTOOLS_REHEADER` and `FQ_LINT`. `MULTIQC` stays missing: the versions report is one of its inputs, so its own version cannot be in it (the nf-core 4.1.0 template leaves it out for the same reason).

## 2026-12-03 – CRAM files may not need `SAMTOOLS_RENAMERG`

**Status:** Fixed in BIOINFO-264 (found while working on BIOINFO-262).

**What:** CRAM stores the read group of each read as an index into the header's `@RG` lines, not as text. Replacing the header of a CRAM with `samtools reheader` therefore renames the `RG:Z` tag of every read too, as long as the `@RG` lines keep their order (`bam_parse_header.py` keeps them in place). `modules/local/samtools/reheader/tests/main.nf.test` (CRAM test) shows it. `BAM_ID_REPAIR` sent CRAMs whose read group IDs hold the old ID to `SAMTOOLS_RENAMERG`, which decodes and re-encodes every read and needs 3x the CRAM size in storage.

**Checked** on a real DRAGEN 4.4.7 CRAM 3.1 (NA12878, 12 read groups whose IDs hold the sample ID), on 10 of its containers (20,000 reads on chr22) copied byte for byte so DRAGEN's encoding is kept:

- DRAGEN stores the read groups as the `RG` data series (an index), not as an `RG:Z` tag.
- After `bam_parse_header.py` and `samtools reheader --no-PG`, `samtools view` (htslib 1.22.1) shows every read identical apart from `RG:Z` renamed. `samtools index`, region queries and `samtools view -r <new ID>` work; `-r <old ID>` finds no reads. The data containers are copied byte for byte (`samtools reheader` only adds a second, empty EOF container).
- Picard `ViewSam` 3.5.0 (htsjdk 5.0.0) shows the same reads as htslib (fields 1 to 11 and `RG`).

**CRAM 3.1 and Picard:** Picard 3.4.0 (htsjdk 4.2.0) cannot read CRAM 3.1 (`CRAM version 3.1 is not supported`, exit code 255, which fails `PICARD_VALIDATESAMFILE`). DRAGEN writes CRAM 3.1 when run with `--cram-version 3.1`. Before this change, a CRAM 3.1 passed `PICARD_VALIDATESAMFILE` only when its read group IDs held the old ID, because `SAMTOOLS_RENAMERG` wrote CRAM 3.0 (`-O cram,version=3.0`). Picard 3.5.0 reads CRAM 3.1.

**Fix:** `BAM_ID_REPAIR` sends every CRAM to `SAMTOOLS_REHEADER`; `SAMTOOLS_RENAMERG` takes BAM only (it fails on a CRAM) and no longer needs the reference, nor does `BAM_ID_REPAIR`. `PICARD_VALIDATESAMFILE` uses Picard 3.5.0. Output CRAMs keep the version of the input CRAM. The CRAM test fixture is now CRAM 3.1.

## 2026-12-03 – Local code without tests

**Status:** Open (after BIOINFO-262).

Every local module now has a module test, except `GATK4_VALIDATEVARIANTS`, `PARSE_DRAGEN`, `WRITE_MANIFEST` and `COMBINE_MANIFESTS`, and every local subworkflow except `bam_file_integrity`, `vcf_file_integrity`, `fastq_file_integrity`, `generate_manifest` and `generate_report`. All of them run in the pipeline tests (`tests/*.nf.test`), which check their published outputs, but not their edge cases. In `-stub` runs, `PARSE_BAM_HEADER` writes no `rg_map`, so `tests/stub.nf.test` sends every BAM/CRAM to `SAMTOOLS_REHEADER`; `SAMTOOLS_RENAMERG` is covered by the real-data tests only.
