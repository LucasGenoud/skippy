# Whisper and Tesseract

This setup runs two services beside Skippy, so voice notes and pictures stay
on your own machine. **Whisper** turns voice notes into text and
**Tesseract** reads the text in images. Both are already connected, for every
account.

Save this as `docker-compose.yml`, in place of the one from
[Set up Skippy](setup.md), and run `docker compose up -d`:

```yaml title="docker-compose.yml"
services:
  server:
    image: ghcr.io/lucasgenoud/skippy:latest
    ports:
      - "8787:8787"
    environment:
      WHISPER_URL: http://whisper:9000
      OCR_URL: http://tesseract:8884
      OCR_LANGUAGES: eng
    volumes:
      - app_data:/data
      - ./backups:/backups
    depends_on:
      whisper:
        condition: service_healthy
      tesseract:
        condition: service_started
    restart: unless-stopped

  whisper:
    image: onerahmet/openai-whisper-asr-webservice:latest
    environment:
      ASR_MODEL: base
      ASR_ENGINE: faster_whisper
    volumes:
      - whisper_cache:/root/.cache
    restart: unless-stopped

  tesseract:
    image: hertzg/tesseract-server:latest
    restart: unless-stopped

volumes:
  app_data:
  whisper_cache:
```

On the first start, Skippy waits for Whisper to be ready. This can take a
minute or two. Tesseract reads English; for other languages, change
`OCR_LANGUAGES`, for example to `fra+eng`.

Both files use the same `app_data` volume, so switching from one to the other
loses nothing.

## Choose a speech model

The `whisper` service uses the `base` speech model, set by `ASR_MODEL`. A
larger model such as `small` is more accurate but slower and uses more memory.
Without a GPU, `large-v3` can take minutes per recording.

## Use a GPU

With an NVIDIA GPU and the NVIDIA Container Toolkit installed, use the GPU
image and give it the GPU:

```yaml
  whisper:
    image: onerahmet/openai-whisper-asr-webservice:latest-gpu
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
```

For another speech model on a GPU, see [Cohere Transcribe](cohere.md).

## Free memory when idle

When nobody records, Whisper can unload its model. To allow it, set
`MODEL_IDLE_TIMEOUT` on the `whisper` service. The model is then unloaded
after that many seconds without a request and loaded again for the next one:

```yaml
  whisper:
    environment:
      MODEL_IDLE_TIMEOUT: 120
```

## Allow a longer first start

The Whisper image checks its own health and allows five minutes to start.
The first start downloads the model, which can take longer for a large one.
To allow more time, add this to the `whisper` service:

```yaml
    healthcheck:
      start_period: 20m
```
