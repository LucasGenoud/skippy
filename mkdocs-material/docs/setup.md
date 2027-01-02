# Install Skippy

Skippy runs in one Docker container. The container includes the web app, the
server and the database.

## Before you start

You need a machine with
[Docker and Docker Compose](https://docs.docker.com/get-started/get-docker/).
Skippy runs on 64-bit Intel, AMD and ARM processors, such as a Raspberry Pi 4.

## Start Skippy

1. Make a new folder. Save this file in it as `docker-compose.yml`:

    ```yaml title="docker-compose.yml"
    services:
      server:
        image: ghcr.io/lucasgenoud/skippy:latest
        ports:
          - "8787:8787"
        volumes:
          - app_data:/data
          - ./backups:/backups
        restart: unless-stopped

    volumes:
      app_data:
    ```

2. In this folder, start Skippy:

    ```sh
    docker compose up -d
    ```

3. Open <http://localhost:8787>. From another device, use the address of your
   server, such as `http://192.168.1.10:8787`.

4. Select **Create account**. To get examples of each feature, select **Fill
   with demo items**.

Skippy is ready. Your notes and files are in the `app_data` volume. Each night,
Skippy saves a [backup](backups.md) in the `backups` folder.

!!! warning "Each person who can open the page can create an account"

    Before you put Skippy on the internet, decide who can open it. To control
    the accounts, use [single sign-on](sso.md) and turn off passwords.

## Select more options

The file above is sufficient for most people. Add an option only if you need it.

| You want | Read |
| --- | --- |
| A domain name and HTTPS | [Domain name and HTTPS](domain.md) |
| AI from OpenAI, Ollama or another provider | [Set up AI services](services.md) |
| Transcription and text recognition on your machine | [Whisper and Tesseract](whisper.md) |
| Fast transcription on an NVIDIA GPU | [Cohere Transcribe](cohere.md) |
| Attached files in S3 storage | [S3 or Garage storage](storage.md) |

## Files in the repository

The [repository](https://github.com/LucasGenoud/skippy) has three Compose files
that are ready to use. They read [all the common settings](configuration.md)
from a `.env` file. They also start a local copy of this documentation on port
8123.

| File | What it runs |
| --- | --- |
| `docker-compose.yml` | Skippy |
| `docker-compose.simple.yml` | Skippy, Whisper and Tesseract |
| `docker-compose.all.yml` | Skippy, Whisper, Tesseract and [Garage](storage.md) |

For example, to use the second file:

```sh
mkdir skippy && cd skippy
curl -fsSLO https://raw.githubusercontent.com/LucasGenoud/skippy/main/docker-compose.simple.yml
docker compose -f docker-compose.simple.yml up -d
```

If your file is not named `docker-compose.yml`, add `-f <file>` after
`docker compose` in all the commands of this documentation.
