# Cohere Transcribe on a GPU

[Cohere Transcribe 2 Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)
is a speech model that replaces Whisper when you have an NVIDIA GPU. It is
small (about 1 GB), fast, and handles 14 languages, French among them.
vLLM serves it with an OpenAI-compatible API, which Skippy reaches through
`TRANSCRIBE_URL`. It needs a GPU and the NVIDIA Container Toolkit; without
one, keep Whisper.

This is the [Whisper and Tesseract](whisper.md) setup with Cohere Transcribe
in place of Whisper. Save it as `docker-compose.yml` in a new folder:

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

Then start it:

```sh
docker compose up -d
```

The first start downloads the model and prepares it for the GPU, which takes
a few minutes. Skippy waits until it is ready.

## Free the GPU when idle

vLLM keeps the model in GPU memory for as long as it runs. With
`TRANSCRIBE_IDLE_SLEEP: 120`, Skippy puts it to sleep after two minutes
without a recording: the model moves to ordinary memory (about 1 GB for the
nano model) and the GPU is almost free again. The next recording wakes it
first, which delays that transcription a little. Remove the variable
to keep the model loaded.

Sleep needs the two settings in the `transcribe` service above,
`--enable-sleep-mode` and `VLLM_SERVER_DEV_MODE: "1"`. The second turns on
vLLM's control endpoints, so do not publish the `transcribe` port outside
the Compose network.

## GPU memory

`--gpu-memory-utilization` is the share of GPU memory vLLM reserves. The nano
model needs little, so `0.3` leaves room for other services on the same GPU,
such as a local LLM. If vLLM stops at startup saying there is not enough
memory for the cache, raise it.

## Larger model

For better accuracy on recordings that mix languages, use the larger model:
replace `CohereLabs/cohere-transcribe-2.0-nano-vllm` with
`CohereLabs/cohere-transcribe-2.0-vllm`. It needs more GPU memory, so raise
`--gpu-memory-utilization` too.

## With a Compose file from the repository

Copy the `transcribe` service and the `transcribe_cache` volume above into
the file, and under the `server` service's `depends_on`, replace `whisper`
with `transcribe`. Then point Skippy at it in `.env`, and start `transcribe`
in place of `whisper`:

```sh
docker compose -f docker-compose.simple.yml up -d server transcribe tesseract
```

```dotenv title=".env"
TRANSCRIBE_URL=http://transcribe:8000/v1
TRANSCRIBE_MODEL=cohere
TRANSCRIBE_IDLE_SLEEP=120
```
