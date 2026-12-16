FROM pytorch/pytorch:2.4.0-cuda12.1-cudnn9-runtime

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    HF_HOME=/workspace/.cache/huggingface \
    PYWORKER_DIR=/workspace/printwork-worker

RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl libgl1 libglib2.0-0 build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace/printwork-worker
COPY requirements.txt ./requirements.txt
COPY requirements-worker.txt ./requirements-worker.txt
COPY server.py worker.py start_server.sh README.md ./
RUN python -m pip install --upgrade pip setuptools==69.5.1 wheel \
    && python -m pip install -r requirements.txt \
    && chmod +x ./start_server.sh

# Model dependencies are installed by start_server.sh after the worker starts.
EXPOSE 8000
CMD ["./start_server.sh"]
