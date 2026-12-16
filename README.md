# Printwork · Stable Fast 3D Vast.ai worker

This folder contains the model-serving layer for Printwork. It is not deployed or billed until a Vast.ai Serverless endpoint is explicitly created.

## Required accounts and access

1. Request access to https://huggingface.co/stabilityai/stable-fast-3d and create a Hugging Face read token.
2. Create a Vast.ai account and API key.
3. Put HF_TOKEN and VAST_API_KEY into Vast deployment secret environment settings. Never commit either token.
4. The worker needs a CUDA GPU. SF3D documents approximately 6 GB VRAM for one image; 16 GB or more is a safer starting point.

## Runtime contract

- Model server: POST /generate
- Request JSON: { "imageDataUrl": "data:image/png;base64,..." }
- Response JSON contains modelDataUrl with the GLB encoded as a data URL.
- GET /health reports model readiness.
- The model is loaded once per worker process; inference is serialized to avoid concurrent CUDA memory spikes.
- Worker startup exits if HF_TOKEN is missing.

## Deployment notes

Vast's documented custom PyWorker flow expects a public Git repository containing worker.py and requirements.txt plus the model server code. This project folder is the source to publish as a dedicated public repository, or copy into an approved private deployment flow. Do not publish any keys or user product images.

The final deployment needs a Vast Serverless image/startup configuration that:
1. installs the official Stability AI SF3D repository requirements,
2. copies this folder to /workspace/printwork-worker,
3. installs requirements-worker.txt,
4. starts start_server.sh,
5. exposes the PyWorker HTTP interface and sets HF_TOKEN as a secret.

Start with cold_workers=0, max_workers=1, and an inactivity timeout so the endpoint can scale down when idle. Confirm exact Vast serverless pricing and queue behavior in the account before enabling it.

## Model and license

Stable Fast 3D is gated on Hugging Face. Commercial use is subject to the Stability AI Community License and requires registration for commercial use. If the licensee and its affiliates exceed USD 1,000,000 annual revenue, an Enterprise License is required. Review the current license before deploying.
