# ComfyUI Unraid App (AMD ROCm, 2x R9700)

Unraid container + template for ComfyUI on AMD Radeon GPUs. Target hardware:
2x Radeon AI PRO R9700 (RDNA4 / gfx1200, 32GB each, 64GB total).

Repo: https://github.com/Aberen/comfyui-rocm

**GitHub builds the image.** Push to `main` → GitHub Actions builds and pushes
`ghcr.io/aberen/comfyui-rocm:latest` (public, pulled anonymously by Unraid).
The Unraid box only pulls — no Docker build or token needed there.

## Layout

```
Dockerfile                     # python 3.12 + ROCm torch 2.15.0 wheel + ComfyUI v0.46.4 (pinned)
docker/entrypoint.sh           # seeds /config on first boot, multi-gpu flag, extra args
docker/install_custom_nodes.sh # bootstrap: ComfyUI-Manager + multiGPU node
template.xml                   # Unraid template (paste raw URL into Add New Container)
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
- **Custom nodes baked in:** ComfyUI-Manager (node management from the UI) and
  comfyui-multiple-gpu (explicit per-model GPU placement). Everything else:
  install via Manager — it lives in /config.
- **GPU passthrough:** `/dev/kfd` + `/dev/dri` + `video` group. Non-privileged.
- **Multi-GPU:** `--multi-gpu` on by default (`COMFYUI_MULTI_GPU=1`) so both
  32GB cards get used for models too big for one card; set the env to `0` to
  pin everything to card 0. The multiGPU node gives per-model control.

## Install (on the Unraid box)

No build step — the image is on GHCR. In the Unraid UI:

1. Docker → Add New Container → paste the template URL into the Repository field:
   ```
   https://raw.githubusercontent.com/Aberen/comfyui-rocm/main/template.xml
   ```
2. Start the container (after stopping other GPU workloads — see below).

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
3. Open `http://<unraid-host>:8188` — check "ComfyUI-Manager" and "MultiGPU"
   appear under the Manager menu / node list.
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
- **Second card not used:** that's normal for models that fit in 32GB. Use
  `--multi-gpu` (default) or the multiGPU node to pin large models across cards.
- **Manager/node dependency break after core update:** Manager → reinstall,
  deps live in /config so a fresh clone+install usually fixes it.
- **Custom node needs a ROCm wheel not on the pip index:** rare; install it in
  the container via Manager, or add it to `docker/install_custom_nodes.sh` and
  bump the image.

## Community Apps listing (after verification)

PR to `unraid/community-apps`:
1. Swap the icon for a proper 256x256 ComfyUI logo (currently the Comfy-Org
   GitHub avatar).
2. Add the template to their `templates/` tree (alphabetical) + the icon asset.
3. Keep `Repository` pointing at `ghcr.io/aberen/comfyui-rocm:latest` (must
   stay public for CA users — it is, by default).
