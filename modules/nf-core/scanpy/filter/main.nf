// Copyright (c) the nf-core community under an open-source MIT license.
// See https://github.com/nf-core/modules for full license, file patching instructions and upstream contributing.

process SCANPY_FILTER {
    tag "${meta.id}"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
        ? 'https://community-cr-prod.seqera.io/docker/registry/v2/blobs/sha256/8e/8e2e626f2e43e75b0f218a91d16c13ac7efd15c6e0618dbc8ce06cd84218ca99/data'
        : 'community.wave.seqera.io/library/python-igraph_python_pyyaml_scanpy:1ea7adbfe9ea8cad'}"

    input:
    tuple val(meta), path(anndata, stageAs: 'inputs/*')
    val min_genes
    val min_cells
    val min_counts_gene
    val min_counts_cell
    val max_mito_percentage
    val symbol_col
    path mito_genes, stageAs: 'reference/*'

    output:
    tuple val(meta), path("${output_file}"), emit: anndata
    path "${prefix}_qc_histograms.png", emit: plots, optional: true
    path "${prefix}_qc_histograms_mqc.json", emit: multiqc_files, optional: true
    path "versions.yml", emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    args = task.ext.args ?: ''
    arguments = groovy.json.JsonOutput.toJson(args)
    prefix = task.ext.prefix ?: "${meta.id}_filtered"
    output_file = anndata.name.endsWith(".zarr") ? "${prefix}.zarr" : "${prefix}.h5ad"
    template('filter.py')

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_filtered"
    output_file = anndata.name.endsWith(".zarr") ? "${prefix}.zarr" : "${prefix}.h5ad"
    args = task.ext.args ?: ''
    """
    if [[ "${output_file}" == *.zarr ]]; then
        mkdir -p "${output_file}"
    else
        touch "${output_file}"
    fi
    if [[ "${args.tokenize().contains('--plot')}" == true ]]; then
        touch "${prefix}_qc_histograms.png" "${prefix}_qc_histograms_mqc.json"
    fi
    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python -c 'import platform; print(platform.python_version())')
        scanpy: \$(python -c 'from importlib.metadata import version; print(version("scanpy"))')
        matplotlib_base: \$(python -c 'from importlib.metadata import version; print(version("matplotlib"))')
        python_igraph: \$(python -c 'from importlib.metadata import version; print(version("igraph"))')
        pyyaml: \$(python -c 'from importlib.metadata import version; print(version("PyYAML"))')
    END_VERSIONS
    """
}
