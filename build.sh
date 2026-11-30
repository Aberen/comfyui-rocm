#!/bin/bash
# FALLBACK: build and push the ComfyUI ROCm image on a machine with Docker.
# Usually not needed — GitHub Actions builds and pushes automatically on
# every push to main.
#
#   export GH_TOKEN=ghp_xxx   # classic PAT with "packages: write" scope
#   ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

GH_USER="${GH_USER:-aberen}"
GH_REPO="${GH_USER}/comfyui-rocm"
: "${GH_TOKEN:?set GH_TOKEN — GitHub token with package write access}"

VERSION="${VERSION:-$(date +%Y%m%d)}"
IMAGE="ghcr.io/${GH_REPO}"

echo "${GH_TOKEN}" | docker login ghcr.io -u "${GH_USER}" --password-stdin

docker build \
    --build-arg COMFYUI_VERSION="${COMFYUI_VERSION:-v0.46.4}" \
    -t "${IMAGE}:${VERSION}" \
    -t "${IMAGE}:latest" \
    .

docker push "${IMAGE}:${VERSION}"
docker push "${IMAGE}:latest"

echo
echo "Done. Pullable from: ${IMAGE}:latest"
