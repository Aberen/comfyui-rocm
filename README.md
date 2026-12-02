# ComfyUI Unraid App (AMD ROCm, 2x R9700)

Unraid container + template for ComfyUI on AMD Radeon GPUs. Tested on
2x Radeon AI PRO R9700 (RDNA4 / gfx1200, 32GB each, 64GB total);
single-card AMD setups work too.

## Layout

```
Dockerfile                     # python 3.12 + ROCm torch 2.15.0 wheel + ComfyUI v0.46.4 (pinned)
docker/entrypoint.sh             # seed /config on first boot, extra-args passthrough
docker/install_custom_nodes.sh # bootstrap ComfyUI-Manager (non-fatal)
templates/comfyui-rocm.xml       # Unraid v2 template (import into templates-user)
.github/workflows/build.yml    # Actions: build + push on every push to main
build.sh                       # fallback: manual build+push from a box with Docker
```

## Key decisions

- **Base:** slim `python:3.12-slim` (bookworm) + `torch==2.15.0+rocm10.0` from the
  official PyTorch wheel index. Same torch version as the official `rocm/pytorch`
  base images, but ~half the size — the official 12.5GB base doesn't fit
  GitHub's 14GB runners.
- **ComfyUI pinned** to release tag `v0.46.4` at build time (`--build-arg`).
- **Build-time guard:** the build fails if pip ever swaps the ROCm torch for a
  CPU build (`assert torch.version.hip`).
- **RDNA4 is official ROCm** — no `HSA_OVERRIDE_GFX_VERSION` hacks.
- **Persistence:** `/mnt/user/appdata/comfyui` → `/config` (models, nodes,
  workflows, output). First boot seeds it from the image; after that the image
  is ignored, so custom-node and workflow state survives image rebuilds.
- **Custom nodes baked in:** ComfyUI-Manager (node management from the UI).
  Node installation is non-fatal — a dead third-party repo can never take the
  app down. The community multiGPU node's upstream is archived and its ROCm
  fork needs an experimental backend, so it is NOT baked in — install it via
  Manager if you want per-model GPU placement. Everything else: Manager, and
  it lives in /config, so it survives image rebuilds.
- **GPU passthrough:** `/dev/kfd` + `/dev/dri` + `video` group. Non-privileged.
- **Multi-GPU:** no flag needed — ComfyUI v0.46.4 has no `--multi-gpu` flag;
  it sees every passed-through card automatically and its memory manager
  overflows to the second card when VRAM fills. Pin with `--cuda-device N`
  (COMFYUI_EXTRA_ARGS env var) if you want one card only. The community
  multiGPU node (via Manager) gives per-model placement.
- **VRAM mode:** the image defaults to `--highvram --disable-mmap` (models
  stay VRAM-resident; no safetensors mmap churn). COMFYUI_EXTRA_ARGS *replaces*
  the default entirely — the VRAM-mode flags are mutually exclusive, so set
  the full flag list you want (e.g. `--lowvram`).

## Install (on the Unraid box)

No build step — the image is on GHCR. On the Unraid box:

1. Install the template once (Unraid terminal):
   ```bash
   curl -o /boot/config/plugins/dockerMan/templates-user/comfyui-rocm.xml \
     https://raw.githubusercontent.com/Aberen/comfyui-rocm/main/templates/comfyui-rocm.xml
   ```
2. Docker → Add New Container → Template → **ComfyUI-ROCm** → Add.
   The Repository field is the image (`ghcr.io/aberen/comfyui-rocm:latest`) —
   never a URL. In advanced view the template carries the `/dev/kfd` +
   `/dev/dri` devices and the `video` group; if your Unraid build strips
   device entries at install, add them to the container after creating it.
3. Start the container (after stopping other GPU workloads — see below).

Fallback (if you ever need to build it yourself): `git clone` the repo on a box
with Docker, `export GH_TOKEN=...`, `./build.sh`.

## Testing checklist (when cards are free)

**Stop other GPU workloads first (e.g. an LLM server) — the cards' 64GB of
VRAM is shared with everything else running on the GPUs.**

1. Start the ComfyUI container.
2. Verify torch sees both cards:
   ```bash
   docker exec -it <container> python -c "import torch; print(torch.cuda.device_count()); [print(torch.cuda.get_device_name(i)) for i in range(torch.cuda.device_count())]"
   ```
   Expected: `2` and two `R9700`-family names.
3. Open `http://<unraid-host>:8188` — check "ComfyUI-Manager" appears under
   the Manager menu / node list.
4. Put a checkpoint in `/mnt/user/appdata/comfyui/models/checkpoints`
   (e.g. SDXL or FLUX dev) and run a small test workflow.
5. Watch `docker logs -f <container>` for ROCm errors; confirm the job actually
   runs on GPU (VRAM usage visible in `rocm-smi` on the host).

## Updates

- **Custom nodes / workflows:** ComfyUI-Manager in the UI — persistent, no rebuild.
- **ComfyUI core:** `docker exec` into the container and
  `cd /config && git pull` (or Manager's "update all").
- **Image (ROCm/torch/ComfyUI base):** bump the base tag or `COMFYUI_VERSION`
  in `Dockerfile` and push — Actions rebuilds and re-pushes automatically.

## Troubleshooting

- **"No GPUs available" / HIP errors on start:** check the container got the
  `video` group and both devices; if your `/dev/kfd` permissions differ,
  flip `Privileged: true` in the template (match whatever group/mode your
  existing GPU containers use).
- **OOM at load time with other GPU workloads running:** expected — stop them
  before using ComfyUI (shared 64GB).
- **Second card not used:** normal for models that fit in 32GB — ComfyUI
  overflows to card 2 automatically when card 1 fills. For explicit per-model
  placement, install the community multiGPU node via Manager.
- **Manager/node dependency break after core update:** Manager → reinstall,
  deps live in /config so a fresh clone+install usually fixes it.
- **Custom node needs a ROCm wheel not on the pip index:** rare; install it in
  the container via Manager, or add it to `docker/install_custom_nodes.sh` and
  bump the image.
