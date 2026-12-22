// Copyright (c) the nf-core community under an open-source MIT license.
// See https://github.com/nf-core/modules for full license, file patching instructions and upstream contributing.

process SCANPY_SCRUBLET {
    tag "${meta.id}"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://community-cr-prod.seqera.io/docker/registry/v2/blobs/sha256/42/4205d478951d4792ba763678726d76f0e75552ce471e89d9ba8f149254157a4f/data'
        : 'community.wave.seqera.io/library/anndata_pandas_pyarrow_pynndescent_pruned:c8666211e3c05eae'}"

    input:
    tuple val(meta), path(h5ad, stageAs: 'input/*')
    val batch_col

    output:
    tuple val(meta), path("${prefix}.h5ad")          , emit: h5ad
    tuple val(meta), path("${prefix}.parquet")       , emit: predictions
    tuple val(meta), path("${prefix}.scores.parquet"), emit: scores
    path "versions.yml"                              , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}_scrublet"
    if (prefix == '__index__') {
        error("Output prefix '__index__' is reserved for cell identifiers")
    }
    template('scrublet.py')

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_scrublet"
    if (prefix == '__index__') {
        error("Output prefix '__index__' is reserved for cell identifiers")
    }
    """
    touch "${prefix}.h5ad"
    touch "${prefix}.parquet"
    touch "${prefix}.scores.parquet"

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python3 -c 'import platform; print(platform.python_version())')
        anndata: \$(python3 -c 'from importlib.metadata import version; print(version("anndata"))')
        pandas: \$(python3 -c 'from importlib.metadata import version; print(version("pandas"))')
        scanpy: \$(python3 -c 'from importlib.metadata import version; print(version("scanpy"))')
        pyarrow: \$(python3 -c 'from importlib.metadata import version; print(version("pyarrow"))')
        pyyaml: \$(python3 -c 'from importlib.metadata import version; print(version("PyYAML"))')
        pynndescent: \$(python3 -c 'from importlib.metadata import version; print(version("pynndescent"))')
        scikit-image: \$(python3 -c 'from importlib.metadata import version; print(version("scikit-image"))')
    END_VERSIONS
    """
}
