//
// Workflow that checks if internal sampleID in BAM/CRAM matches with sample_registration id and renames sampleid if not
//
include { SAMTOOLS_INDEX     } from '../../../modules/nf-core/samtools/index/main'
include { SAMTOOLS_REHEADER } from '../../../modules/local/samtools/reheader/main'
include { PARSER_PARSEBAM  as PARSE_BAM_HEADER } from '../../../modules/local/header_parser/parsebam/main'
include { SAMTOOLS_RENAMERG } from '../../../modules/local/samtools/renamerg/main'

workflow BAM_ID_REPAIR {

    take:
    ch_input // channel: [ mandatory ] meta, bam/cram, bai/crai

    main:
    ch_versions = channel.empty()
    ch_logs = channel.empty()

    ch_bam_header = ch_input
        .map { meta, bam, _bai ->
            [ meta, bam, meta.old_id, meta.sample ]
        }

    PARSE_BAM_HEADER(ch_bam_header)

    // BAM files whose read group IDs contain the old sample ID need the RG:Z
    // tag of every read renamed (one pass over the reads). The other files only
    // need their header replaced, CRAM included: CRAM stores the read group of
    // each read as an index into the header's @RG lines, not as text, so the
    // reads follow the renamed @RG lines (bam_parse_header.py keeps their order).
    ch_branch = ch_input
        .join(PARSE_BAM_HEADER.out.header)
        .join(PARSE_BAM_HEADER.out.rg_map, remainder: true)
        .branch { meta, bam, _bai, header, rg_map ->
            rename_rg: rg_map && bam.getExtension() == 'bam'
                return [ meta, bam, header, rg_map ]
            reheader_only: true
                return [ meta, bam, header ]
        }

    SAMTOOLS_RENAMERG(ch_branch.rename_rg)

    // Replace header in bam/cram
    SAMTOOLS_REHEADER(ch_branch.reheader_only)

    ch_bam = SAMTOOLS_RENAMERG.out.bam
        .mix(SAMTOOLS_REHEADER.out.bam)

    // index new reheaded file
    SAMTOOLS_INDEX(ch_bam)

    index_ch = SAMTOOLS_INDEX.out.bai
        .mix(SAMTOOLS_INDEX.out.crai)
        .mix(SAMTOOLS_INDEX.out.csi)

    bam_bai = ch_bam
                .join( index_ch )

    // Gather versions of all tools used
    ch_versions = ch_versions.mix(SAMTOOLS_INDEX.out.versions.first())

    ch_logs = ch_input
        .join( bam_bai )
        .map { meta, bam, _bai, new_bam, _new_bai ->
            def log_msg = "INFO - Successfully processed ${meta.fileType} - ${meta.sample}: ${bam.getName()} -> ${new_bam.getName()}"
            [ meta, log_msg ]
        }

    emit:
    bam_bai                     // channel: [ val(meta), path(bam/cram), path(bai/crai) ]
    logs = ch_logs                     // channel: [ val(meta), val(log_msg) ]
    versions = ch_versions       // channel: [ path(versions.yml) ]
}
