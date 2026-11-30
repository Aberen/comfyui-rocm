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

echo "[entrypoint] starting ComfyUI on 0.0.0.0:${PORT}"
# No GPU flags by default: ComfyUI (v0.46.4 has no --multi-gpu flag) sees every
# passed-through card and its memory manager spreads models across them.
# Pass flags via COMFYUI_EXTRA_ARGS, e.g. "--cuda-device 1" to pin to one card.
exec python "${CONFIG_DIR}/main.py" \
    --listen 0.0.0.0 \
    --port "${PORT}" \
    ${COMFYUI_EXTRA_ARGS:-}
