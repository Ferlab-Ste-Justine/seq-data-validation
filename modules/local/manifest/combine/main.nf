process COMBINE_MANIFESTS {
    tag "${meta.id}"
    label 'process_single'

    input:
    tuple val(meta), path(manifest_omics), path(manifest_others)

    output:
    tuple val(meta), path("manifest_${prefix}.tsv"), emit: manifest

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    // Either manifest can be missing: a sample with only "other" files (CSV,
    // JSON, ...) has no FASTQ/BAM/VCF manifest. Keep the header of the first one.
    def combine_cmd = !manifest_omics ? "cat ${manifest_others}"
        : manifest_others ? "cat ${manifest_omics} <(sed 1d ${manifest_others})"
        : "cat ${manifest_omics}"
    """
    ${combine_cmd} > manifest_${prefix}.tsv
    """

    // Same as the script: it only merges the small manifest files
    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    def combine_cmd = !manifest_omics ? "cat ${manifest_others}"
        : manifest_others ? "cat ${manifest_omics} <(sed 1d ${manifest_others})"
        : "cat ${manifest_omics}"
    """
    ${combine_cmd} > manifest_${prefix}.tsv
    """
}
