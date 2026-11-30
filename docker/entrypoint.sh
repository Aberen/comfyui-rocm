#!/bin/bash
# ComfyUI entrypoint: first-boot seeding of /config, custom-node bootstrap, then exec main.py.
set -euo pipefail

CONFIG_DIR="/config"
APP_DIR="/opt/ComfyUI"
PORT="${COMFYUI_PORT:-8188}"
MULTI_GPU="${COMFYUI_MULTI_GPU:-1}"

# First boot: seed the persistent /config from the baked-in ComfyUI.
if [ ! -f "${CONFIG_DIR}/main.py" ]; then
    echo "[entrypoint] first boot: seeding ${CONFIG_DIR} from ${APP_DIR}"
    cp -a "${APP_DIR}/." "${CONFIG_DIR}/"
fi

# Custom nodes are idempotent: cloned only when missing.
bash /opt/install_custom_nodes.sh

MULTI_GPU_ARGS=()
[ "$MULTI_GPU" = "1" ] && MULTI_GPU_ARGS+=(--multi-gpu)

echo "[entrypoint] starting ComfyUI on 0.0.0.0:${PORT} (COMFYUI_MULTI_GPU=${MULTI_GPU})"
exec python "${CONFIG_DIR}/main.py" \
    --listen 0.0.0.0 \
    --port "${PORT}" \
    ${MULTI_GPU_ARGS[@]+"${MULTI_GPU_ARGS[@]}"} \
    ${COMFYUI_EXTRA_ARGS:-}
