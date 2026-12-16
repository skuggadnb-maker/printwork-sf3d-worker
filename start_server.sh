#!/usr/bin/env bash
set -euo pipefail

mkdir -p /var/log
touch /var/log/printwork-sf3d.log

if [[ -z "${HF_TOKEN:-}" ]]; then
  echo "HF_TOKEN is required. Request access to stabilityai/stable-fast-3d on Hugging Face and add a read token." | tee -a /var/log/printwork-sf3d.log
  exit 1
fi

export HUGGING_FACE_HUB_TOKEN="$HF_TOKEN"
export HF_HOME="${HF_HOME:-/workspace/.cache/huggingface}"

cd /workspace/stable-fast-3d
python -m uvicorn server:app --app-dir /workspace/printwork-worker --host 0.0.0.0 --port 8000 >> /var/log/printwork-sf3d.log 2>&1 &
SERVER_PID=$!

for _ in $(seq 1 240); do
  if curl -fsS http://127.0.0.1:8000/health >/dev/null 2>&1; then
    break
  fi
  if ! kill -0 "$SERVER_PID" 2>/dev/null; then
    cat /var/log/printwork-sf3d.log
    exit 1
  fi
  sleep 1
done

python /workspace/printwork-worker/worker.py
