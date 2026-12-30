# Attachments in S3 or Garage

By default, attachments are files in the `app_data` volume. This setup keeps
them in Garage instead, an S3-compatible store that runs beside Skippy, along
with Whisper and Tesseract. Notes stay in Skippy's database in `app_data`.

For another S3 service, set `STORAGE` and `S3_*` as listed in
[Configuration](configuration.md#attachment-storage).

!!! warning "Attachments do not move"

    Skippy does not copy files between `app_data` and S3. After a switch, files
    uploaded before it no longer open, so choose before you upload.

1. Save this as `docker-compose.yml` in a new folder:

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
          STORAGE: s3
          S3_URL: http://garage:3900
          S3_REGION: garage
          S3_ACCESS_KEY: ${S3_ACCESS_KEY:?Set S3_ACCESS_KEY in .env}
          S3_SECRET_KEY: ${S3_SECRET_KEY:?Set S3_SECRET_KEY in .env}
        volumes:
          - app_data:/data
          - ./backups:/backups
        depends_on:
          whisper:
            condition: service_healthy
          tesseract:
            condition: service_started
          garage:
            condition: service_healthy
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

      garage:
        image: dxflrs/garage:v2.3.0
        command: ["/garage", "server", "--single-node", "--default-bucket"]
        environment:
          GARAGE_RPC_SECRET: ${GARAGE_RPC_SECRET:?Set GARAGE_RPC_SECRET in .env}
          GARAGE_DEFAULT_ACCESS_KEY: ${GARAGE_DEFAULT_ACCESS_KEY:?Set GARAGE_DEFAULT_ACCESS_KEY in .env}
          GARAGE_DEFAULT_SECRET_KEY: ${GARAGE_DEFAULT_SECRET_KEY:?Set GARAGE_DEFAULT_SECRET_KEY in .env}
          GARAGE_DEFAULT_BUCKET: sticky-notes-attachments
        configs:
          - source: garage
            target: /etc/garage.toml
        volumes:
          - garage_meta:/var/lib/garage/meta
          - garage_data:/var/lib/garage/data
        healthcheck:
          test: ["CMD", "/garage", "status"]
          interval: 5s
          timeout: 5s
          retries: 12
          start_period: 30s
        restart: unless-stopped

    volumes:
      app_data:
      whisper_cache:
      garage_meta:
      garage_data:

    configs:
      garage:
        content: |
          metadata_dir = "/var/lib/garage/meta"
          data_dir = "/var/lib/garage/data"
          db_engine = "sqlite"
          replication_factor = 1
          rpc_bind_addr = "[::]:3901"
          rpc_public_addr = "127.0.0.1:3901"

          [s3_api]
          s3_region = "garage"
          api_bind_addr = "[::]:3900"
          root_domain = ".s3.garage"

          [admin]
          api_bind_addr = "[::]:3903"
    ```

    Or download the repository's file instead:

    ```sh
    mkdir skippy && cd skippy
    curl -fsSLO https://raw.githubusercontent.com/LucasGenoud/skippy/main/docker-compose.all.yml
    ```

2. Create the Garage keys. Skippy and Garage must share the same access key
   and secret key, so the script writes each one twice. Run it once:

    ```sh
    access_key="GK$(openssl rand -hex 12)"
    secret_key="$(openssl rand -hex 32)"
    cat >> .env <<EOF
    GARAGE_RPC_SECRET=$(openssl rand -hex 32)
    GARAGE_DEFAULT_ACCESS_KEY=$access_key
    GARAGE_DEFAULT_SECRET_KEY=$secret_key
    S3_ACCESS_KEY=$access_key
    S3_SECRET_KEY=$secret_key
    EOF
    ```

    Keep `.env` private. It holds the keys to your attachments.

3. Start the stack:

    ```sh
    docker compose up -d
    ```

    With the repository's file:

    ```sh
    docker compose -f docker-compose.all.yml up -d server whisper tesseract garage
    ```

Garage sets itself up on the first start, including the bucket Skippy stores
attachments in.
