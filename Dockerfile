# ComfyUI for AMD ROCm GPUs (RDNA3/RDNA4 — tested on 2x R9700; single cards work too)
# Slim build so it fits GitHub Actions runners (14GB disk): python base + official
# ROCm torch wheel from the PyTorch index. Same torch (2.15.0) as the official
# rocm/pytorch 10.x base images. RDNA4 (gfx1200) is an official ROCm target —
# no HSA_OVERRIDE_GFX_VERSION needed.
FROM python:3.12-slim

ARG COMFYUI_VERSION=v0.46.4

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        curl \
        libnuma1 \
        libglib2.0-0 \
        libgl1 \
    && rm -rf /var/lib/apt/lists/*

# ROCm PyTorch from the official wheel index (rocm10.0 line).
RUN pip install --index-url https://download.pytorch.org/whl/rocm10.0 \
        torch==2.15.0 torchvision

WORKDIR /opt
# requirements.txt lists torch/torchvision unpinned -> satisfied above, skipped.
RUN git clone --depth 1 --branch "${COMFYUI_VERSION}" https://github.com/Comfy-Org/ComfyUI.git \
    && pip install -r ComfyUI/requirements.txt

# Fail the build if pip swapped the ROCm torch for a CPU build.
RUN python -c "import torch; assert torch.version.hip, 'torch lost its ROCm (HIP) build'; print('torch', torch.__version__, 'ROCm', torch.version.hip)"

COPY docker/entrypoint.sh /entrypoint.sh
COPY docker/install_custom_nodes.sh /opt/install_custom_nodes.sh
RUN chmod +x /entrypoint.sh /opt/install_custom_nodes.sh

# ComfyUI port. VRAM mode is set by the entrypoint (--highvram --disable-mmap);
# override the whole flag set with COMFYUI_EXTRA_ARGS (e.g. "--cuda-device 1").
ENV COMFYUI_PORT=8188

EXPOSE 8188
HEALTHCHECK --interval=60s --timeout=10s --start-period=180s \
    CMD curl -fsS http://127.0.0.1:8188/system_stats >/dev/null || exit 1

ENTRYPOINT ["/entrypoint.sh"]
