#!/bin/bash -ue

# Dump parameters to yaml file
cat <<- END_YAML_PARAMS > params.yml
${yaml_content}
END_YAML_PARAMS

# Create output directory
mkdir "${notebook_parameters.artifact_dir}"

# Set environment variables needed for Quarto rendering
export XDG_CACHE_HOME="./.xdg_cache_home"
export XDG_DATA_HOME="./.xdg_data_home"

if [ "\${TMPDIR:-}" = . ]; then
    mkdir -p .quarto-tmp
    export TMPDIR="\$PWD/.quarto-tmp" TMP="\$PWD/.quarto-tmp"
fi

# Wave environments keep CA certificates in the environment prefix.
if [ -z "\${SYSTEM_CERTIFICATE_PATH:-}" ]; then
    for cert in "\${CONDA_PREFIX:-}/ssl/cacert.pem" /opt/wave/.pixi/envs/default/ssl/cacert.pem; do
        if [ -r "\$cert" ]; then
            export SYSTEM_CERTIFICATE_PATH="\$cert"
            break
        fi
    done
fi

# Without a _quarto.yml here, Quarto searches parent directories for a project and can
# pick one outside the task (https://github.com/quarto-dev/quarto-cli/issues/14980)
[ -e _quarto.yml ] || printf 'project:\\n  type: default\\n' > _quarto.yml

# Fix Quarto for Apptainer (see https://community.seqera.io/t/confusion-over-why-a-tool-works-in-docker-but-fails-in-singularity-when-the-installation-doesnt-differ-i-e-using-wave-micromamba/1244)
ENV_QUARTO=/opt/conda/etc/conda/activate.d/quarto.sh
set +u
if [ -z "\${QUARTO_DENO}" ] && [ -f "\${ENV_QUARTO}" ]; then
    source "\${ENV_QUARTO}"
fi
set -u

# Set parallelism for BLAS/MKL etc. to avoid over-booking of resources
export MKL_NUM_THREADS="${task.cpus}"
export OPENBLAS_NUM_THREADS="${task.cpus}"
export OMP_NUM_THREADS="${task.cpus}"
export NUMBA_NUM_THREADS="${task.cpus}"

# Render notebook
quarto render \\
    "${notebook}" \\
    ${args} \\
    --execute-params params.yml \\
    --output "${prefix}.html"

# Check that notebook package versions is exported
if [ ! -f versions.csv ]; then
    echo "ERROR: versions.csv not found; the notebook must write out [tool,version] pairs used within it." >&2
    exit 1
fi

# Write notebook package versions to YAML
cat <<- END_VERSIONS > versions.yml
"${task.process}":
\$(awk -F',' '{printf "    %s: %s\\n", \$1, \$2}' versions.csv)
END_VERSIONS
