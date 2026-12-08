process SAMTOOLS_RENAMERG {
    tag "$meta.id"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/samtools:1.22.1--h96c455f_0' :
        'biocontainers/samtools:1.22.1--h96c455f_0' }"

    input:
    tuple val(meta), path(input, stageAs: 'input/*'), path(header), path(rg_map) // channel: [ val(meta), path(bam), path(new header), path(rg_map: old RGID <tab> new RGID) ]

    output:
    tuple val(meta), path("*.bam"), emit: bam
    path "versions.yml"           , topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
    // BAM only. CRAM stores the read group of each read as an index into the
    // header's @RG lines, so SAMTOOLS_REHEADER renames its reads too.
    if (input.getExtension() != 'bam') error "SAMTOOLS_RENAMERG takes BAM files only, got a .${input.getExtension()} file: use SAMTOOLS_REHEADER for CRAM files."
    if ("$input" == "${prefix}.bam") error "Input and output names are the same, set prefix in module configuration to disambiguate!"
    // One pass over the reads: replace the header with the new one, and rename
    // the RG:Z tag of each read whose read group ID is listed in rg_map
    // (samtools addreplacerg can only assign a single read group).
    """
    samtools view --no-PG -@ ${task.cpus} $input \\
        | awk -v map=${rg_map} '
            BEGIN {
                FS = OFS = "\\t"
                while ((getline line < map) > 0) { split(line, ids, "\\t"); new_rg[ids[1]] = ids[2] }
            }
            {
                for (i = 12; i <= NF; i++) {
                    if (substr(\$i, 1, 5) == "RG:Z:") {
                        rg = substr(\$i, 6)
                        if (rg in new_rg) \$i = "RG:Z:" new_rg[rg]
                        break
                    }
                }
                print
            }' \\
        | cat ${header} - \\
        | samtools view --no-PG -@ ${task.cpus} -O bam $args -o ${prefix}.bam -

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version |& sed '1!d ; s/samtools //')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    if (input.getExtension() != 'bam') error "SAMTOOLS_RENAMERG takes BAM files only, got a .${input.getExtension()} file: use SAMTOOLS_REHEADER for CRAM files."
    if ("$input" == "${prefix}.bam") error "Input and output names are the same, set prefix in module configuration to disambiguate!"
    """
    touch ${prefix}.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version |& sed '1!d ; s/samtools //')
    END_VERSIONS
    """
}
