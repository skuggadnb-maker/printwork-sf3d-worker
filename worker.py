from vastai import Worker, WorkerConfig, HandlerConfig, LogActionConfig

config = WorkerConfig(
    model_server_url="http://127.0.0.1",
    model_server_port=8000,
    model_log_file="/var/log/printwork-sf3d.log",
    handlers=[
        HandlerConfig(
            route="/generate",
            allow_parallel_requests=False,
            max_queue_time=240.0,
            workload_calculator=lambda payload: 100.0,
        )
    ],
    log_action_config=LogActionConfig(
        on_load=["PRINTWORK_SF3D_READY"],
        on_error=["SF3D_INFERENCE_ERROR:", "Traceback (most recent call last):"],
        on_info=["Loading stabilityai/stable-fast-3d"],
    ),
)

Worker(config).run()
