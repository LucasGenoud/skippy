# Set up Skippy

Skippy runs in Docker, in one container. Save this as `docker-compose.yml` in
a new folder:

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

Start it:

```sh
docker compose up -d
```

Then open <http://localhost:8787> and create an account. From another device,
use port 8787 on your server's address.

That is the whole setup. Notes and attachments are in the `app_data` volume,
and a [backup](backups.md) is saved every night in the `backups` folder.

## Add voice, search and AI

Each runs on a service you choose, hosted or your own, and is set up in the
app: see [Voice, search and AI](services.md). To run speech and image
recognition on the same machine as Skippy, use the
[Whisper and Tesseract](whisper.md) setup.

## Use a domain name

Behind a reverse proxy, tell Skippy its public address:

```yaml
services:
  server:
    environment:
      PUBLIC_URL: https://notes.example.com
```

Password reset emails and [single sign-on](sso.md)
need it too.

## Everyday commands

| Task | Command |
| --- | --- |
| Update | `docker compose pull`, then `docker compose up -d` |
| Stop | `docker compose down` (your data is kept) |
| See the logs | `docker compose logs -f server` |
| Apply a change | `docker compose up -d` |

## Files in the repository

The repository has the same setups, ready to download. They also read the
[optional settings](configuration.md) from a `.env` file, and can serve these
docs locally.

| File | What runs |
| --- | --- |
| `docker-compose.yml` | Skippy |
| `docker-compose.simple.yml` | Skippy, Whisper, Tesseract |
| `docker-compose.all.yml` | Skippy, Whisper, Tesseract, and [Garage for attachments](storage.md) |

```sh
mkdir skippy && cd skippy
curl -fsSLO https://raw.githubusercontent.com/LucasGenoud/skippy/main/docker-compose.simple.yml
docker compose -f docker-compose.simple.yml up -d
```

With these files, add `-f <file>` to every command, as above. The docs are
then at <http://localhost:8123>; set `DOCS_PORT` in `.env` to use another port.
