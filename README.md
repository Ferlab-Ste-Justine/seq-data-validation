# Ferlab-Ste-Justine/seq-data-validation

[![nf-test](https://img.shields.io/badge/unit_tests-nf--test-337ab7.svg)](https://www.nf-test.com)
[![Nextflow](https://img.shields.io/badge/version-%E2%89%A524.10.5-green?style=flat&logo=nextflow&logoColor=white&color=%230DC09D&link=https%3A%2F%2Fnextflow.io)](https://www.nextflow.io/)
[![nf-core template version](https://img.shields.io/badge/nf--core_template-3.3.2-green?style=flat&logo=nfcore&logoColor=white&color=%2324B064&link=https%3A%2F%2Fnf-co.re)](https://github.com/nf-core/tools/releases/tag/3.3.2)

## Introduction

**Ferlab-Ste-Justine/seq-data-validation** is a bioinformatics pipeline that validates the integrity and format of sequencing data files including FASTQ, BAM/CRAM, and VCF/GVCF files. It performs a series of checks to ensure that the files are not corrupted, conform to expected formats, and (optionally) contain valid variant information. The pipeline generates a comprehensive report summarizing the validation results for each file. Optionally, it can replace sample IDs in the data files based on a user-provided mapping.

## Pipeline Summary

The pipeline consists of three streams to validate different types of sequencing data, with an optional module that replaces sample IDs with new IDs provided by the user.

**_Sample ID Replacement module (optional):_**

- **FASTQ** - Replace sample ID in file names.
- **BAM/CRAM** - Parse and update header, replacing any occurrences of sample ID using custom scripts and `samtools reheader`. When read group IDs contain the sample ID, every read group is renamed in the header and in the `RG:Z` tag of each read, keeping reads in their own read group (lane, flowcell, library).
- **VCF/GVCF** - Parse and update header, replacing any occurrences of sample ID using custom scripts and `bcftools reheader`.
- **Text files** - Replace sample ID occurrences in any text file using custom scripts.

It accepts a mixed input of data files and internally separates the files by data type, running the relevant stream.

At the end, it produces a set of data files with updated sample IDs.

![IDRepairDiagram](docs/images/Ferlab-seq-data-IDrepair.drawio.png)

**_Main Validation Streams:_**

- **FASTQ** - Verify fastq integrity and matching pairs (if PE) with `fq lint` and `seqfu check`.
- **BAM/CRAM** - Validate file integrity, format, checks reference, validate index, and diagnose erros with `samtools quickcheck` and `picard validateSamFile`.
- **GVCF/VCF** - Validate integrity, format, and (optionally) variants with `gatk4 validateVariants`.

It accepts a mixed input of FASTQ, BAM/CRAM, and VCF/GVCF files and internally separates the files by data type, running the relevant stream.

At the end, it produces a report summarising the status (PASS/FAIL) of each submitted data file and index, visualized with MultiQC.

![DataValidationDiagram](docs/images/Ferlab-seq-data-validation.drawio.png)

This schema was done using [draw.io](https://app.diagrams.net/) with the good pratices recommended by the nf-core community. See [nf-core Graphic Design](https://nf-co.re/docs/guidelines/graphic_design).

## Usage

> [!TIP]
> If you are new to Nextflow and nf-core, please refer to [this page](https://nf-co.re/docs/usage/installation) on how to set-up Nextflow. Make sure to [test your setup](https://nf-co.re/docs/usage/introduction#how-to-run-a-pipeline) with `-profile test` before running the workflow on actual data.

First, prepare a samplesheet with your input data that looks as follows:

`samplesheet.csv`:

```csv
participant,sample,file_type,file1,file2
P001,S001,FASTQ,sample1_R1.fastq.gz,sample1_R2.fastq.gz
P001,S001,BAM,sample1.bam,sample1.bam.bai
P001,S001,GVCF,sample1.gvcf,sample1.gvcf.idx
```

Each row represents a data file or a pair of files (FASTQ pairs or data file and its index). The `file_type` column indicates the type of data (FASTQ, BAM, CRAM, VCF, GVCF). The `file1` and `file2` columns contain the paths to the data files. For single-end FASTQ files or data files without an index, leave the `file2` column empty.

[!NOTE] If running the optional Sample ID Replacement module `--replace_sample_id true`, prepare a CSV file mapping old sample IDs to new sample IDs:

`sample_id_map.csv`:

```csv
oldID,newID
S001,NEW_S001
S002,NEW_S002
```

> [!CAUTION] The `newID` values must exactly match `sample` in the input samplesheet. `oldID` values must be contained within the internal sample IDs of the data files for the replacement to work correctly.

`params.json`:
Parameters can be provided via a JSON or YAML file. Alternatively, parameters can be provided directly via the command line. It can also be a mix of both command-line parameters and a parameters file.

When input contains CRAM or GVCF files, reference genome files must be provided. Here is an example `params.json` file for running the pipeline with sample ID replacement:

```json
{
  "input": "samplesheet.csv",
  "outdir": "results/",
  "replace_sample": true,
  "id_mapping": "sample_id_map.csv",
  "fasta": "/path/to/reference.fasta",
  "fai": "/path/to/reference.fasta.fai",
  "fasta_dict": "/path/to/reference.dict"
}
```

## Running the pipeline

- To run locally or in a virtual machine, use Docker:

  ```bash
  nextflow run Ferlab-Ste-Justine/seq-data-validation -profile docker \
      -r v1.1.1 \
      -params-file params.json
  ```

  or with a combination of a parameters file and command-line parameters:

  ```bash
  nextflow run Ferlab-Ste-Justine/seq-data-validation -profile docker \
      -r v1.1.1 \
      --input samplesheet.csv \
      --outdir <OUTDIR> \
      --replace_sample_id true \
      -params-file params.json
  ```

  > [!NOTE] Parameters provided via the command line will override those provided in the parameters file if there are any conflicts.

- In a production environment with a specific configuration and parameters:

  ```bash
  nextflow -c app.config run Ferlab-Ste-Justine/seq-data-validation \
      -r v1.1.1 \
      --input samplesheet.csv \
      --outdir <OUTDIR> \
      -params-file params.json
  ```

  > [!WARNING]
  > Please provide pipeline parameters via the CLI or Nextflow `-params-file` option. Custom config files including those provided by the `-c` Nextflow option can be used to provide any configuration _**except for parameters**_; see [docs](https://nf-co.re/docs/usage/getting_started/configuration#custom-configuration-files).

## Credits

Ferlab-Ste-Justine/seq-data-validation was originally written by Georgette Femerling, Samantha Yuen, Félix-Antoine Le Sieur, Lysiane Bouchard, David Morais.

We thank the Ferlab team and its partners for their support and collaboration in the development of this pipeline.

## Contributions and Support

If you would like to contribute to this pipeline, please see the [contributing guidelines](.github/CONTRIBUTING.md).

## Citations

<!-- TODO nf-core: Add citation for pipeline after first release. Uncomment lines below and update Zenodo doi and badge at the top of this file. -->
<!-- If you use Ferlab-Ste-Justine/seq-data-validation for your analysis, please cite it using the following doi: [10.5281/zenodo.XXXXXX](https://doi.org/10.5281/zenodo.XXXXXX) -->

An extensive list of references for the tools used by the pipeline can be found in the [`CITATIONS.md`](CITATIONS.md) file.

This pipeline uses code and infrastructure developed and maintained by the [nf-core](https://nf-co.re) community, reused here under the [MIT license](https://github.com/nf-core/tools/blob/main/LICENSE).

> **The nf-core framework for community-curated bioinformatics pipelines.**
>
> Philip Ewels, Alexander Peltzer, Sven Fillinger, Harshil Patel, Johannes Alneberg, Andreas Wilm, Maxime Ulysse Garcia, Paolo Di Tommaso & Sven Nahnsen.
>
> _Nat Biotechnol._ 2020 Feb 13. doi: [10.1038/s41587-020-0439-x](https://dx.doi.org/10.1038/s41587-020-0439-x).
