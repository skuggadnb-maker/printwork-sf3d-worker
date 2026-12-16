import base64
import io

from PIL import Image, ImageDraw
from vastai import (
    BenchmarkConfig,
    HandlerConfig,
    LogActionConfig,
    Worker,
    WorkerConfig,
)


def benchmark_payload():
    """Create a small synthetic bottle image for Vast's one-time worker benchmark."""
    image = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((176, 150, 336, 438), radius=34, fill=(35, 83, 145, 255))
    draw.rectangle((220, 100, 292, 158), fill=(35, 83, 145, 255))
    draw.rounded_rectangle((215, 72, 297, 112), radius=10, fill=(25, 25, 25, 255))
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    encoded = base64.b64encode(buffer.getvalue()).decode("ascii")
    return {"imageDataUrl": "data:image/png;base64," + encoded}


config = WorkerConfig(
    model_server_url="http://127.0.0.1",
    model_server_port=8000,
    model_log_file="/var/log/printwork-sf3d.log",
    model_healthcheck_url="http://127.0.0.1:8000/health",
    handlers=[
        HandlerConfig(
            route="/generate",
            allow_parallel_requests=False,
            max_queue_time=240.0,
            workload_calculator=lambda payload: 100.0,
            benchmark_config=BenchmarkConfig(
                generator=benchmark_payload,
                runs=1,
                concurrency=1,
                do_warmup=False,
            ),
        )
    ],
    log_action_config=LogActionConfig(
        on_load=["PRINTWORK_SF3D_READY"],
        on_error=["SF3D_INFERENCE_ERROR:", "Traceback (most recent call last):"],
        on_info=["Loading stabilityai/stable-fast-3d"],
    ),
)

Worker(config).run()
