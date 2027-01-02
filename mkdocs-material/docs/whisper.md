# Whisper and Tesseract

This setup runs two more services next to Skippy. Your recordings and pictures
stay on your machine.

- **Whisper** changes voice notes into text.
- **Tesseract** reads the text in pictures.

## Start the services

1. Save this file as `docker-compose.yml`. If you already have the file from
   [Install Skippy](setup.md), replace it. Your notes do not change.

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

2. If your pictures are not in English, change `OCR_LANGUAGES`. For example, use
   `fra+eng` for French and English.

3. Start the services:

    ```sh
    docker compose up -d
    ```

The first start can take some minutes, because Whisper downloads its model.
Skippy starts when Whisper is ready. The two services then work for all the
accounts.

## Select a speech model

`ASR_MODEL` sets the speech model. The default in this file is `base`. A larger
model, such as `small`, is more accurate. But it is slower and uses more memory.
Without a GPU, `large-v3` can take minutes for each recording.

## Use a GPU

You need an NVIDIA GPU and the NVIDIA Container Toolkit. Change the image of the
`whisper` service and add the GPU:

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

[Cohere Transcribe](cohere.md) is an alternative for a GPU.

## Release memory

Whisper can remove its model from memory when there are no recordings. Set the
number of seconds to wait:

```yaml
  whisper:
    environment:
      MODEL_IDLE_TIMEOUT: 120
```

Whisper loads the model again for the next recording.

## Give more time to the first start

Whisper has 5 minutes to start. The download of a large model can take longer.
To give it more time, add this to the `whisper` service:

```yaml
    healthcheck:
      start_period: 20m
```
