#!/usr/bin/env python3

import argparse
import json
import os
import platform
import shlex

# These are needed to prevent errors during import of scanpy
# when using singularity/apptainer
os.environ["MPLCONFIGDIR"] = "./tmp/mpl"
os.environ["NUMBA_CACHE_DIR"] = "./tmp/numba"

from importlib.metadata import version
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import yaml
from threadpoolctl import threadpool_limits

threadpool_limits(int("${task.cpus}"))

input_file = "${anndata}"
output_file = "${output_file}"

input_suffix = Path(input_file).suffix
if input_suffix == ".h5ad":
    adata = ad.read_h5ad(input_file)
elif input_suffix == ".zarr":
    adata = ad.read_zarr(input_file)
else:
    raise ValueError(f"Unsupported AnnData input format: {input_suffix}")

key_added = "${key_added}"

parser = argparse.ArgumentParser(allow_abbrev=False)
parser.add_argument("--input-layer", default="X")
parser.add_argument("--log-normalize", action="store_true")
parser.add_argument("--parquet", action="store_true")
options = parser.parse_args(shlex.split(json.loads(r""" ${arguments} """)))

analysis_layer = None if options.input_layer == "X" else options.input_layer
if analysis_layer is not None and analysis_layer not in adata.layers:
    raise ValueError(f"Input layer {analysis_layer!r} is absent from adata.layers")

if options.log_normalize:
    output_layer = "pca_log1p"
    if output_layer in adata.layers:
        raise ValueError(f"Normalisation output layer {output_layer!r} already exists")
    source = adata.X if analysis_layer is None else adata.layers[analysis_layer]
    adata.layers[output_layer] = source.copy()
    sc.pp.normalize_total(adata, layer=output_layer)
    sc.pp.log1p(adata, layer=output_layer)
    analysis_layer = output_layer

sc.pp.pca(adata, layer=analysis_layer, random_state=0, key_added=key_added)

# Round coordinates to stabilise output hashes.
adata.obsm[key_added] = np.round(adata.obsm[key_added], 8)

output_suffix = Path(output_file).suffix
if output_suffix == ".h5ad":
    adata.write_h5ad(output_file, compression="gzip")
elif output_suffix == ".zarr":
    with ad.settings.override(zarr_write_format=2):
        adata.write_zarr(output_file)
else:
    raise ValueError(f"Unsupported AnnData output format: {output_suffix}")

df = pd.DataFrame(adata.obsm[key_added], index=adata.obs_names)
embedding_file = "${embedding_file}"
if options.parquet:
    df.columns = df.columns.astype(str)
    df.reset_index(names="__index__").to_parquet(embedding_file, engine="pyarrow", index=False, compression="snappy")
else:
    df.to_pickle(embedding_file)

versions = {
    "python": platform.python_version(),
    "scanpy": version("scanpy"),
    "python_igraph": version("igraph"),
    "pyyaml": version("PyYAML"),
    "pandas": version("pandas"),
    "pyarrow": version("pyarrow"),
    "leidenalg": version("leidenalg"),
}
with open("versions.yml", "w") as handle:
    yaml.safe_dump({"${task.process}": versions}, handle)
