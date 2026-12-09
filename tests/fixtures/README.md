# Test fixtures

Small files for module and subworkflow tests, where `data-test/` (the S3 test dataset) has no file with the needed property. Each BAM/CRAM is generated from the `.sam` file of the same name, kept next to it.

## `alignment/`

| File                                          | What it is                                                                                                                                                                                        |
| --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `tiny.fa` (`.fai`, `.dict`)                   | 200 bp reference, contig `chrT`                                                                                                                                                                   |
| `sample1_rgid_with_id.{sam,bam,cram}`         | 4 reads in 2 read groups whose IDs hold the sample ID (`sample1_L1`, `sample1_L2`): BAM reads need their `RG:Z` renamed. The CRAM is CRAM 3.1, which DRAGEN can write and Picard reads from 3.5.0 |
| `sample1_rgid_without_id.{sam,bam}`           | Same reads, read group IDs without the sample ID (`FC1.1`, `FC1.2`): only the header changes                                                                                                      |
| `S001_rgid_with_id.header.sam`, `.rg_map.tsv` | New header and read group ID map for `sample1` → `S001`, as `PARSER_PARSEBAM` writes them                                                                                                         |
| `S001_rgid_without_id.header.sam`             | New header for `sample1_rgid_without_id`                                                                                                                                                          |
| `missing_read_group.{sam,bam}`                | `sample1_rgid_with_id` without the `@RG` line of `sample1_L2`: Picard reports `READ_GROUP_NOT_FOUND`                                                                                              |
| `truncated.bam`                               | First 300 bytes of `sample1_rgid_with_id.bam`: no BGZF EOF block                                                                                                                                  |

Regenerate the BAM/CRAM files with samtools 1.22.1, from this folder:

```bash
samtools faidx tiny.fa
samtools dict tiny.fa | sed 's/\tUR:[^\t]*//' > tiny.dict
for s in sample1_rgid_with_id sample1_rgid_without_id missing_read_group; do
    samtools view --no-PG -b -o $s.bam $s.sam && samtools index $s.bam
done
# CRAM: write it with the reference, then put back the header of the SAM so @SQ has no UR: path
samtools view --no-PG -T tiny.fa -O cram,version=3.1 -o tmp.cram sample1_rgid_with_id.sam
grep '^@' sample1_rgid_with_id.sam > header.sam
samtools reheader --no-PG header.sam tmp.cram > sample1_rgid_with_id.cram && rm tmp.cram header.sam
samtools index sample1_rgid_with_id.cram
head -c 300 sample1_rgid_with_id.bam > truncated.bam
```

## `fastq/`

| File                               | What it is                                                                                                 |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| `SRR764716_2.first2reads.fastq.gz` | First 2 reads of `data-test/fastq/NA21118/SRR764716_2.filt.sub50.fastq.gz`: an R2 with fewer reads than R1 |
