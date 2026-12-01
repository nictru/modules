// Copyright (c) the nf-core community under an open-source MIT license.
// See https://github.com/nf-core/modules for full license, file patching instructions and upstream contributing.

process SCANPY_PCA {
    tag "${meta.id}"
    label 'process_medium'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://community-cr-prod.seqera.io/docker/registry/v2/blobs/sha256/8f/8f8e43bfea40f384db72a635038d6dfa776155850b820ae063a3ab458957b561/data'
        : 'community.wave.seqera.io/library/leidenalg_pyarrow_python-igraph_python_pruned:8631c4d5e6493952'}"

    input:
    tuple val(meta), path(anndata, stageAs: 'inputs/*')
    val key_added

    output:
    tuple val(meta), path("${output_file}"), emit: anndata
    tuple val(meta), path("${embedding_file}"), emit: obsm
    path "versions.yml", emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    args = task.ext.args ?: ''
    arguments = groovy.json.JsonOutput.toJson(args)
    prefix = task.ext.prefix ?: "${meta.id}_pca"
    embedding_file = args.tokenize().contains("--parquet") ? "X_${prefix}.parquet" : "X_${prefix}.pkl"
    output_file = anndata.name.endsWith(".zarr") ? "${prefix}.zarr" : "${prefix}.h5ad"
    template('pca.py')

    stub:
    args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}_pca"
    embedding_file = args.tokenize().contains("--parquet") ? "X_${prefix}.parquet" : "X_${prefix}.pkl"
    output_file = anndata.name.endsWith(".zarr") ? "${prefix}.zarr" : "${prefix}.h5ad"
    """
    if [[ "${output_file}" == *.zarr ]]; then
        mkdir -p "${output_file}"
    else
        touch "${output_file}"
    fi
    touch "${embedding_file}"
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python -c 'import platform; print(platform.python_version())')
        scanpy: \$(python -c 'from importlib.metadata import version; print(version("scanpy"))')
        pandas: \$(python -c 'from importlib.metadata import version; print(version("pandas"))')
        pyarrow: \$(python -c 'from importlib.metadata import version; print(version("pyarrow"))')
        leidenalg: \$(python -c 'from importlib.metadata import version; print(version("leidenalg"))')
        python_igraph: \$(python -c 'from importlib.metadata import version; print(version("igraph"))')
        pyyaml: \$(python -c 'from importlib.metadata import version; print(version("PyYAML"))')
    END_VERSIONS
    """
}
