#!/bin/bash
# ComfyUI entrypoint: first-boot seeding of /config, custom-node bootstrap, then exec main.py.
set -euo pipefail

CONFIG_DIR="/config"
APP_DIR="/opt/ComfyUI"
PORT="${COMFYUI_PORT:-8188}"

# First boot: seed the persistent /config from the baked-in ComfyUI.
if [ ! -f "${CONFIG_DIR}/main.py" ]; then
    echo "[entrypoint] first boot: seeding ${CONFIG_DIR} from ${APP_DIR}"
    cp -a "${APP_DIR}/." "${CONFIG_DIR}/"
fi

# Custom nodes are idempotent: cloned only when missing.
bash /opt/install_custom_nodes.sh

# Default VRAM flags (v0.46.4): keep models VRAM-resident, no safetensors mmap
# page-cache churn. COMFYUI_EXTRA_ARGS (if set) REPLACES these entirely — the
# VRAM-mode flags are a mutually exclusive group, so we never append to them.
DEFAULT_ARGS="--highvram --disable-mmap"
MAIN_ARGS="${COMFYUI_EXTRA_ARGS:-${DEFAULT_ARGS}}"

echo "[entrypoint] starting ComfyUI on 0.0.0.0:${PORT} (args: ${MAIN_ARGS:-<none>})"
exec python "${CONFIG_DIR}/main.py" \
    --listen 0.0.0.0 \
    --port "${PORT}" \
    ${MAIN_ARGS}
