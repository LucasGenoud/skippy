# S3 or Garage storage

Skippy usually keeps attached files in the `app_data` volume. Most people do not
need to change this.

You can keep the files in S3 storage instead. Your notes stay in the database in
`app_data`.

!!! warning "Select the storage before you add files"

    Skippy does not move files between `app_data` and S3. After a change, the
    files that you added before do not open.

## Use Garage

Garage is S3-compatible storage that runs next to Skippy. This setup also
includes [Whisper and Tesseract](whisper.md).

1. Make a new folder. Save this file in it as `docker-compose.yml`:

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

2. In the same folder, make the keys. Do this only one time:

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

    Skippy and Garage use the same two keys. Thus, the command writes each of
    them two times.

3. Start the services:

    ```sh
    docker compose up -d
    ```

Garage makes its storage bucket at the first start. Keep the `.env` file
private, because it contains the keys to your files.

## Use another S3 service

1. At your provider, make an access key. If this key cannot create buckets, also
   make a bucket. Its name must end with `attachments`, such as
   `my-notes-attachments`.
2. Add these variables to the `server` service:

    ```yaml
    services:
      server:
        environment:
          STORAGE: s3
          S3_URL: https://s3.example.com
          S3_REGION: us-east-1
          S3_ACCESS_KEY: your-access-key
          S3_SECRET_KEY: your-secret-key
          S3_BUCKET_PREFIX: my-notes-
    ```

3. Apply the change:

    ```sh
    docker compose up -d
    ```

Skippy adds `attachments` to `S3_BUCKET_PREFIX` to get the name of the bucket.
