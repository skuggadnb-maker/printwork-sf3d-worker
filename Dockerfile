FROM pytorch/pytorch:2.4.0-cuda12.1-cudnn9-runtime

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    HF_HOME=/workspace/.cache/huggingface

RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl libgl1 libglib2.0-0 build-essential \
    && rm -rf /var/lib/apt/lists/*

RUN python -m pip install --upgrade pip setuptools==69.5.1 wheel

RUN git clone --depth 1 https://github.com/Stability-AI/stable-fast-3d.git /workspace/stable-fast-3d \
    && python -m pip install -r /workspace/stable-fast-3d/requirements.txt

WORKDIR /workspace/printwork-worker
COPY requirements-worker.txt ./requirements-worker.txt
RUN python -m pip install -r requirements-worker.txt
COPY server.py worker.py start_server.sh README.md ./
RUN chmod +x ./start_server.sh

EXPOSE 8000
CMD ["./start_server.sh"]
