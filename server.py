import base64
import binascii
import io
import os
import tempfile
import threading
from pathlib import Path

import rembg
import torch
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from PIL import Image

from sf3d.system import SF3D
from sf3d.utils import remove_background, resize_foreground

app = FastAPI(title="Printwork Stable Fast 3D Worker", version="0.1.0")
MODEL_ID = os.getenv("SF3D_MODEL_ID", "stabilityai/stable-fast-3d")
TEXTURE_RESOLUTION = int(os.getenv("SF3D_TEXTURE_RESOLUTION", "1024"))
MAX_IMAGE_BYTES = 8 * 1024 * 1024
model = None
rembg_session = None
inference_lock = threading.Lock()


class GenerateRequest(BaseModel):
    imageDataUrl: str = Field(min_length=30)


@app.on_event("startup")
def load_model():
    global model, rembg_session
    if not torch.cuda.is_available():
        raise RuntimeError("Stable Fast 3D worker requires a CUDA GPU.")
    print(f"Loading {MODEL_ID} onto CUDA…", flush=True)
    model = SF3D.from_pretrained(MODEL_ID, config_name="config.yaml", weight_name="model.safetensors")
    model.to("cuda")
    model.eval()
    rembg_session = rembg.new_session()
    print("PRINTWORK_SF3D_READY", flush=True)


@app.get("/health")
def health():
    return {"ready": model is not None, "model": MODEL_ID}


@app.post("/generate")
def generate(payload: GenerateRequest):
    if model is None or rembg_session is None:
        raise HTTPException(status_code=503, detail="Model is still loading.")
    if not payload.imageDataUrl.startswith("data:image/") or "," not in payload.imageDataUrl:
        raise HTTPException(status_code=400, detail="Expected an image data URL.")
    try:
        raw = base64.b64decode(payload.imageDataUrl.split(",", 1)[1], validate=True)
    except (binascii.Error, ValueError):
        raise HTTPException(status_code=400, detail="Invalid base64 image.")
    if len(raw) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image exceeds the 8 MB limit.")
    try:
        image = Image.open(io.BytesIO(raw)).convert("RGBA")
    except Exception:
        raise HTTPException(status_code=400, detail="Unsupported or corrupt image.")

    with inference_lock:
        try:
            image = resize_foreground(remove_background(image, rembg_session), 0.85)
            with torch.inference_mode(), torch.autocast(device_type="cuda", dtype=torch.bfloat16):
                mesh, _ = model.run_image([image], bake_resolution=TEXTURE_RESOLUTION, remesh=None, vertex_count=-1)
            with tempfile.TemporaryDirectory(prefix="printwork-sf3d-") as tmp:
                output_path = Path(tmp) / "product.glb"
                mesh.export(str(output_path), include_normals=True)
                glb_bytes = output_path.read_bytes()
            if len(glb_bytes) < 100:
                raise RuntimeError("The generated GLB file is empty.")
            return {
                "modelDataUrl": "data:model/gltf-binary;base64," + base64.b64encode(glb_bytes).decode("ascii"),
                "format": "glb",
                "bytes": len(glb_bytes),
                "provider": "Stable Fast 3D",
            }
        except HTTPException:
            raise
        except Exception as exc:
            print(f"SF3D_INFERENCE_ERROR: {type(exc).__name__}: {exc}", flush=True)
            raise HTTPException(status_code=500, detail="3D generation failed. Check worker logs.")
