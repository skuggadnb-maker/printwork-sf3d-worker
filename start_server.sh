#!/usr/bin/env bash
set -euo pipefail

LOGFILE=/var/log/printwork-sf3d.log
mkdir -p /var/log /workspace
touch "$LOGFILE"
exec > >(tee -a "$LOGFILE") 2>&1

echo "[printwork] startup at $(date -u +'%FT%TZ')"

# Ensure the minimal OS tools and SF3D runtime libraries are present.
if ! command -v git >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1 || ! ldconfig -p 2>/dev/null | grep -q "libGL.so.1"; then
  apt-get update
  apt-get install -y --no-install-recommends git curl libgl1 libglib2.0-0 build-essential
  rm -rf /var/lib/apt/lists/*
fi

WORKER_DIR="${PYWORKER_DIR:-/workspace/printwork-worker}"
WORKER_REPO="${PYWORKER_REPO:-https://github.com/skuggadnb-maker/printwork-sf3d-worker.git}"
MODEL_DIR="${SF3D_REPO_DIR:-/workspace/stable-fast-3d}"

if [[ -z "${HF_TOKEN:-}" ]]; then
  echo "HF_TOKEN is required. Request access to stabilityai/stable-fast-3d on Hugging Face and add a read token as a Vast secret."
  exit 1
fi

export HUGGING_FACE_HUB_TOKEN="$HF_TOKEN"
export HF_HOME="${HF_HOME:-/workspace/.cache/huggingface}"
mkdir -p "$HF_HOME"

# The Vast template runs this script as its on-start command. Pull the public
# worker source unless it was already copied into a custom Docker image.
if [[ ! -f "$WORKER_DIR/worker.py" ]]; then
  rm -rf "$WORKER_DIR"
  git clone --depth 1 "$WORKER_REPO" "$WORKER_DIR"
fi

# Install the PyWorker SDK and the lightweight API layer first.
python -m pip install --upgrade pip setuptools==69.5.1 wheel
python -m pip install --no-cache-dir -r "$WORKER_DIR/requirements.txt"

# Fetch and install the official, gated Stable Fast 3D implementation.
if [[ ! -f "$MODEL_DIR/requirements.txt" ]]; then
  rm -rf "$MODEL_DIR"
  git clone --depth 1 https://github.com/Stability-AI/stable-fast-3d.git "$MODEL_DIR"
fi
(cd "$MODEL_DIR" && python -m pip install --no-cache-dir -r requirements.txt)

cd "$WORKER_DIR"
mkdir -p /var/log

echo "[printwork] launching SF3D model server..."
python -m uvicorn server:app --app-dir "$WORKER_DIR" --host 127.0.0.1 --port 8000 >> "$LOGFILE" 2>&1 &
SERVER_PID=$!

READY=0
for _ in $(seq 1 600); do
  if curl -fsS http://127.0.0.1:8000/health >/dev/null 2>&1; then
    READY=1
    break
  fi
  if ! kill -0 "$SERVER_PID" 2>/dev/null; then
    echo "[printwork] SF3D server exited during startup."
    exit 1
  fi
  sleep 1
done

if [[ "$READY" -ne 1 ]]; then
  echo "[printwork] SF3D did not become ready within 600 seconds."
  kill "$SERVER_PID" 2>/dev/null || true
  exit 1
fi

echo "[printwork] model server ready; starting Vast PyWorker..."
exec python "$WORKER_DIR/worker.py"
