# Printwork · Stable Fast 3D Vast.ai worker

This repository contains the Printwork model API and Vast PyWorker. It is public because Vast's custom worker setup fetches source from a public Git repository. **Never commit API keys, Hugging Face tokens, customer images, or generated customer assets here.**

## What it does

- Accepts `POST /generate` with `{"imageDataUrl":"data:image/png;base64,..."}`.
- Removes the background, runs Stability AI Stable Fast 3D on a CUDA GPU, and returns a GLB in `modelDataUrl`.
- Vast PyWorker exposes the `/generate` route and forwards requests to the local model server on port 8000.
- The model is loaded once per worker. Inference is serialized to avoid concurrent GPU memory spikes.

## Prerequisites

1. Request access to [Stable Fast 3D on Hugging Face](https://huggingface.co/stabilityai/stable-fast-3d).
2. Create a Hugging Face read token and store it as the secret environment variable `HF_TOKEN` in Vast. Do not put it in this repository or in a public template command.
3. Review the [Stability AI Community License](https://stability.ai/community-license) and complete the required commercial-use registration before using this for commercial Printwork workflows. An Enterprise License is required if the licensee and its affiliates exceed USD 1,000,000 annual revenue.
4. Create a Vast.ai Serverless custom template using a CUDA PyTorch image, this repository URL, and the startup script below.

## Vast template startup

Use a PyTorch CUDA runtime image compatible with SF3D, for example:

`pytorch/pytorch:2.4.0-cuda12.1-cudnn9-runtime`

Set these template environment variables:

- `PYWORKER_REPO=https://github.com/skuggadnb-maker/printwork-sf3d-worker.git`
- `PYWORKER_DIR=/workspace/printwork-worker`
- `HF_TOKEN` as a secret in Vast account/template environment settings (never as a literal in a command or GitHub file).

Set the template's on-start command to:

```bash
wget -qO- https://raw.githubusercontent.com/skuggadnb-maker/printwork-sf3d-worker/main/start_server.sh | bash
```

The startup script clones the worker repository, installs its dependencies, clones the official SF3D repository, installs SF3D's pinned dependencies, loads the gated model, waits for the model API to become ready, and starts the Vast PyWorker.

The model API listens on localhost port 8000; the PyWorker exposes the Serverless `/generate` route. The endpoint URL will be supplied by Vast after the endpoint/workergroup is created. The Printwork Convex action must use that exact URL with `/generate` and a Bearer API key.

## Cost-safe initial settings

- `cold_workers=0`
- `max_workers=1`
- Keep the endpoint inactive when not testing.
- Do not create a permanently hot worker; Vast charges for active GPU time.
- Check the exact GPU hourly price, disk/storage charges, startup behavior, and billing controls in the Vast console before enabling the endpoint.

## Model limitations

Stable Fast 3D infers a presentation mesh from a single image. It is not a manufacturer CAD model and does not establish physical dimensions or approved print zones. Continue using verified manufacturer dimensions and print specifications for production decisions.
