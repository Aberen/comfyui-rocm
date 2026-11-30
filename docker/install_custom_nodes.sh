#!/bin/bash
# Bootstrap the persistent custom nodes in /config/custom_nodes.
# NON-FATAL BY DESIGN: a dead node repo or network hiccup must never take
# ComfyUI down — the user can install the node later via ComfyUI-Manager.
NODES_DIR="/config/custom_nodes"
mkdir -p "${NODES_DIR}"

install_node() {
    local url="$1" name="$2"
    if [ -d "${NODES_DIR}/${name}" ]; then
        return 0
    fi
    echo "[nodes] cloning ${name} <- ${url}"
    if git clone --depth 1 "${url}" "${NODES_DIR}/${name}" 2>/dev/null; then
        if [ -f "${NODES_DIR}/${name}/requirements.txt" ]; then
            pip install --no-cache-dir -r "${NODES_DIR}/${name}/requirements.txt" \
                || echo "[nodes] WARNING: ${name} deps failed to install"
        fi
    else
        rm -rf "${NODES_DIR}/${name}"
        echo "[nodes] WARNING: could not clone ${name} — install it later via ComfyUI-Manager"
    fi
    return 0
}

# Baked-in node: Manager only.
# The community multiGPU node (pollockjj/ComfyUI-MultiGPU) is archived, and its
# ROCm fork (Zakhrov) requires an experimental out-of-tree backend — not safe
# to bake in. Install it via Manager if you need per-model GPU placement.
install_node https://github.com/Comfy-Org/ComfyUI-Manager comfyui-manager

echo "[nodes] custom nodes ready"
