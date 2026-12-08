process WRITE_MANIFEST {
    tag "$meta.id"
    label 'process_single'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/python:3.9--1':
        'biocontainers/python:3.9--1' }"

    input:
    tuple val(meta), val(types), path(files)

    output:
    tuple val(meta), path("*_manifest.tsv"), emit: manifest
    path "versions.yml"       , topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}"
    def args = task.ext.args ?: ''
    def file_list = files.join(' ')
    def types_list = types.join(' ')
    """
    write_manifest.py \\
        --sample ${prefix} \\
        --types ${types_list} \\
        --files ${file_list} \\
        -o ${prefix}_manifest.tsv \\
        ${args}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        write_manifest.py: \$(write_manifest.py --version)
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    def file_list = files.join(' ')
    def types_list = types.join(' ')
    """
    printf "submitter_sample_id\\tsubmitter_file_name\\tfile_size\\tfile_md5sum\\tfile_type\\n" > ${prefix}_manifest.tsv
    files=(${file_list})
    types=(${types_list})
    for i in "\${!files[@]}"; do
        printf "${prefix}\\t\${files[\$i]}\\t0\\td41d8cd98f00b204e9800998ecf8427e\\t\${types[\$i]}\\n" >> ${prefix}_manifest.tsv
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        write_manifest.py: \$(write_manifest.py --version)
    END_VERSIONS
    """
}
