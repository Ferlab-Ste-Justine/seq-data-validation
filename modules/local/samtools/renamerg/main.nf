process SAMTOOLS_RENAMERG {
    tag "$meta.id"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/samtools:1.22.1--h96c455f_0' :
        'biocontainers/samtools:1.22.1--h96c455f_0' }"

    input:
    tuple val(meta), path(input, stageAs: 'input/*'), path(header), path(rg_map) // channel: [ val(meta), path(bam/cram), path(new header), path(rg_map: old RGID <tab> new RGID) ]
    path(reference)

    output:
    tuple val(meta), path("*.{bam,cram}"), emit: bam
    path "versions.yml"           , topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
    def file_type = input.getExtension()
    def out_fmt = (args.contains('-O') || args.contains('--output-fmt')) ? '' : "-O ${file_type}"
    def ref_arg = reference ? "--reference ${reference}" : ''
    if ("$input" == "${prefix}.${file_type}") error "Input and output names are the same, set prefix in module configuration to disambiguate!"
    // When writing CRAM, htslib adds UR:<reference path in the work dir> to each
    // @SQ line: put back the new header as is, so outputs are reproducible and
    // don't expose internal paths (cheap for CRAM: only the header is rewritten).
    def out_file = file_type == 'cram' ? "${prefix}.renamerg.tmp" : "${prefix}.${file_type}"
    def restore_header = file_type == 'cram' ? "samtools reheader --no-PG ${header} ${out_file} > ${prefix}.${file_type} && rm ${out_file}" : ''
    // Both samtools commands of the pipe read the reference at the same time to
    // decode and encode CRAM. Without a .fai next to it, each builds one, and one
    // can read the other's partly written index and fail ("ref ... not present").
    // Build it once first.
    def index_reference = reference && file_type == 'cram' ? "[ -e ${reference}.fai ] || samtools faidx ${reference}" : ''
    // One pass over the reads: replace the header with the new one, and rename
    // the RG:Z tag of each read whose read group ID is listed in rg_map
    // (samtools addreplacerg can only assign a single read group).
    """
    ${index_reference}
    samtools view --no-PG -@ ${task.cpus} $ref_arg $input \\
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
        | samtools view --no-PG -@ ${task.cpus} $ref_arg $out_fmt $args -o ${out_file} -
    ${restore_header}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version |& sed '1!d ; s/samtools //')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    def file_type = input.getExtension()
    if ("$input" == "${prefix}.${file_type}") error "Input and output names are the same, set prefix in module configuration to disambiguate!"
    """
    touch ${prefix}.${file_type}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version |& sed '1!d ; s/samtools //')
    END_VERSIONS
    """
}
