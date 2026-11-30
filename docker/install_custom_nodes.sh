#!/bin/bash
# Bootstrap the persistent custom nodes in /config/custom_nodes.
# Anything beyond this lives in ComfyUI-Manager at runtime.
set -euo pipefail

NODES_DIR="/config/custom_nodes"
mkdir -p "${NODES_DIR}"

install_node() {
    local url="$1" name="$2"
    if [ -d "${NODES_DIR}/${name}" ]; then
        return 0
    fi
    echo "[nodes] cloning ${name} <- ${url}"
    git clone --depth 1 "${url}" "${NODES_DIR}/${name}"
    if [ -f "${NODES_DIR}/${name}/requirements.txt" ]; then
        pip install --no-cache-dir -r "${NODES_DIR}/${name}/requirements.txt"
    fi
}

# Workflow manager (install/update/remove nodes from the UI)
install_node https://github.com/Comfy-Org/ComfyUI-Manager comfyui-manager
# Explicit per-model GPU placement for multi-GPU rigs
install_node https://github.com/pythongosssss/comfyui-multiple-gpu comfyui-multiple-gpu

echo "[nodes] custom nodes ready"
