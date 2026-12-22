#!/usr/bin/env python3

import os
import platform
from importlib.metadata import version

os.environ["MPLCONFIGDIR"] = "./tmp/mpl"
os.environ["NUMBA_CACHE_DIR"] = "./tmp/numba"
os.environ["XDG_CACHE_HOME"] = os.path.abspath("./tmp")

import scanpy as sc
import yaml
from anndata.acc import A
from threadpoolctl import threadpool_limits

threadpool_limits(int("${task.cpus}"))
sc.settings.n_jobs = int("${task.cpus}")

prefix = "${prefix}"
batch_col = "${batch_col ?: ''}"
adata = sc.io.read_h5ad("${h5ad}")
cell_ids = adata.obs_names
if cell_ids.hasnans or not cell_ids.is_unique or not all(isinstance(cell, str) for cell in cell_ids):
    raise ValueError("Doublet predictions require unique, non-null string cell IDs")

if batch_col and batch_col not in adata.obs:
    raise ValueError(f"Batch column {batch_col!r} not found in adata.obs")
batch = A.obs[batch_col] if batch_col and adata.obs[batch_col].nunique() > 1 else None
sc.pp.scrublet(adata, batch=batch)
if batch is not None:
    # H5AD requires string keys in nested metadata.
    scrublet = adata.uns["scrublet"]
    scrublet["batches"] = {str(key): results for key, results in scrublet["batches"].items()}

adata.obs["predicted_doublet"] = adata.obs["predicted_doublet"].astype(bool)
predictions = adata.obs[["predicted_doublet"]].rename(columns={"predicted_doublet": prefix})
predictions.reset_index(names="__index__").to_parquet(
    f"{prefix}.parquet", index=False, engine="pyarrow", compression="snappy"
)
scores = adata.obs[["doublet_score"]].rename(columns={"doublet_score": "scrublet_score"})
scores.reset_index(names="__index__").to_parquet(
    f"{prefix}.scores.parquet", index=False, engine="pyarrow", compression="snappy"
)

adata = adata[~adata.obs["predicted_doublet"]].copy()
adata.write_h5ad(f"{prefix}.h5ad", compression="gzip")

versions = {
    "${task.process}": {
        "python": platform.python_version(),
        "anndata": version("anndata"),
        "pandas": version("pandas"),
        "scanpy": version("scanpy"),
        "pyarrow": version("pyarrow"),
        "pyyaml": version("PyYAML"),
        "pynndescent": version("pynndescent"),
        "scikit-image": version("scikit-image"),
    }
}

with open("versions.yml", "w") as output:
    yaml.safe_dump(versions, output)
