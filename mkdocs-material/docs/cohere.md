# Cohere Transcribe on a GPU

[Cohere Transcribe 2 Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)
is a fast speech model that replaces Whisper. It has a size of approximately
1 GB and knows 14 languages, which include French.

## Before you start

You need an NVIDIA GPU and the NVIDIA Container Toolkit. If you do not have
them, use [Whisper](whisper.md).

## Start the services

1. Save this file as `docker-compose.yml`. If you already have a file from this
   documentation, replace it. Your notes do not change.

    ```yaml title="docker-compose.yml"
    services:
      server:
        image: ghcr.io/lucasgenoud/skippy:latest
        ports:
          - "8787:8787"
        environment:
          TRANSCRIBE_URL: http://transcribe:8000/v1
          TRANSCRIBE_MODEL: cohere
          TRANSCRIBE_IDLE_SLEEP: 120
          OCR_URL: http://tesseract:8884
          OCR_LANGUAGES: eng
        volumes:
          - app_data:/data
          - ./backups:/backups
        depends_on:
          transcribe:
            condition: service_healthy
          tesseract:
            condition: service_started
        restart: unless-stopped

      transcribe:
        image: vllm/vllm-openai:cohere-asr-v2
        command:
          - CohereLabs/cohere-transcribe-2.0-nano-vllm
          - --served-model-name=cohere
          - --trust-remote-code
          - --gpu-memory-utilization=0.3
          - --enable-sleep-mode
        environment:
          VLLM_SERVER_DEV_MODE: "1"
        ipc: host
        volumes:
          - transcribe_cache:/root/.cache/huggingface
        healthcheck:
          test: ["CMD", "python3", "-c", "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"]
          interval: 30s
          start_period: 20m
        deploy:
          resources:
            reservations:
              devices:
                - driver: nvidia
                  count: all
                  capabilities: [gpu]
        restart: unless-stopped

      tesseract:
        image: hertzg/tesseract-server:latest
        restart: unless-stopped

    volumes:
      app_data:
      transcribe_cache:
    ```

2. Start the services:

    ```sh
    docker compose up -d
    ```

The first start takes some minutes, because vLLM downloads and prepares the
model. Skippy starts when the model is ready.

!!! warning "Do not publish the port of the `transcribe` service"

    `VLLM_SERVER_DEV_MODE` turns on control functions that have no password.
    Keep this service inside the Compose network.

## Set the GPU memory

`--gpu-memory-utilization` sets the part of the GPU memory that vLLM reserves.
The value `0.3` keeps memory available for other programs, such as a local AI
model. If vLLM stops because it does not have sufficient memory, increase the
value.

## Release the GPU

After 2 minutes without a recording, Skippy puts the model to sleep. The model
then uses approximately 1 GB of the usual memory and almost no GPU memory. The
next recording wakes the model and takes a little longer.

`TRANSCRIBE_IDLE_SLEEP` sets this time in seconds. To keep the model on the GPU,
remove the variable. Sleep also needs `--enable-sleep-mode` and
`VLLM_SERVER_DEV_MODE: "1"`.

## Use the larger model

The larger model is more accurate when a recording has more than one language.

1. Replace `CohereLabs/cohere-transcribe-2.0-nano-vllm` with
   `CohereLabs/cohere-transcribe-2.0-vllm`.
2. Increase `--gpu-memory-utilization`.

## Use a Compose file from the repository

1. Copy the `transcribe` service and the `transcribe_cache` volume into the
   file.
2. In `depends_on` of the `server` service, replace `whisper` with `transcribe`.
3. Add these lines to `.env`:

    ```dotenv title=".env"
    TRANSCRIBE_URL=http://transcribe:8000/v1
    TRANSCRIBE_MODEL=cohere
    TRANSCRIBE_IDLE_SLEEP=120
    ```

4. Start the services without Whisper:

    ```sh
    docker compose -f docker-compose.simple.yml up -d server transcribe tesseract
    ```
