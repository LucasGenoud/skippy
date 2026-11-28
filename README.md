# Skippy

Skippy is a self-hosted notes app for the web, iOS, Android, macOS, and
Windows. It supports offline work, collaboration, and optional AI services.

<a href="https://apps.apple.com/us/app/skippy-notes/id6829535007"><img src="mkdocs-material/docs/assets/app-store-badge.svg" alt="Download on the App Store" height="40"></a>

The full documentation is an [MkDocs Material site](mkdocs-material/docs/index.md). Start
it with:

```sh
docker compose up -d docs
```

Open <http://localhost:8123>. The app itself remains available at
<http://localhost:8787>.

## Screenshots

<table>
  <tr>
    <td><a href="mkdocs-material/docs/assets/screenshots/skippy-desktop-masonry.png"><img src="mkdocs-material/docs/assets/screenshots/skippy-desktop-masonry.png" alt="Masonry notes" width="420"></a></td>
    <td><a href="mkdocs-material/docs/assets/screenshots/skippy-desktop-board-features.png"><img src="mkdocs-material/docs/assets/screenshots/skippy-desktop-board-features.png" alt="Kanban board" width="420"></a></td>
  </tr>
  <tr>
    <td><a href="mkdocs-material/docs/assets/screenshots/skippy-desktop-editor.png"><img src="mkdocs-material/docs/assets/screenshots/skippy-desktop-editor.png" alt="Desktop note editor" width="420"></a></td>
    <td><a href="mkdocs-material/docs/assets/screenshots/skippy-mobile-overview.png"><img src="mkdocs-material/docs/assets/screenshots/skippy-mobile-overview.png" alt="Mobile board view" width="420"></a></td>
  </tr>
  <tr>
    <td><a href="mkdocs-material/docs/assets/screenshots/skippy-mobile-editor.png"><img src="mkdocs-material/docs/assets/screenshots/skippy-mobile-editor.png" alt="Mobile note editor" width="420"></a></td>
  </tr>
</table>

## Features

- Text, Markdown, checklist, audio, drawing, counter/habit tracker, image, and attachment notes; a note that is just a link shows as a bookmark
- Nested checklists with up to three levels, reminders, labels, and links
- Links between notes: type `[[` to link one, and see what links back
- Workspaces, collections, masonry, list, and Kanban board layouts
- Shared smart views, live sync, collaboration, version history, archive, and trash
- Offline edits with automatic synchronization when the connection returns
- Semantic search, optional transcription, OCR, and OpenAI-compatible AI tools
- Share-sheet intake, keyboard shortcuts, dark mode, exports, and home-screen widgets
- New notes from Siri, Shortcuts, Control Center and the Action Button on iOS,
  and from a quick-settings tile or the app icon's shortcuts on Android
- Import from Google Keep through a Google Takeout export
- An MCP server, so AI assistants such as Claude can search, read, and add to notes

## Docker deployment

Skippy is published as `ghcr.io/lucasgenoud/skippy:latest`. There are three
setups. Copy the one you want into `docker-compose.yml` in a new folder, then
run `docker compose up -d` and open <http://localhost:8787>.

### Basic

Skippy alone. Notes and attachments stay in the `app_data` volume.

```yaml
services:
  server:
    image: ghcr.io/lucasgenoud/skippy:latest
    ports:
      - "8787:8787"
    volumes:
      - app_data:/data
    restart: unless-stopped

volumes:
  app_data:
```

### Voice and image text

Adds Whisper, which turns recordings into text, and Tesseract, which reads text
in pictures so search can find it. The first start waits for Whisper to load.

```yaml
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
    healthcheck:
      test: ["CMD", "curl", "-fsS", "http://localhost:9000/docs"]
      interval: 10s
      timeout: 5s
      retries: 10
      start_period: 90s
    restart: unless-stopped

  tesseract:
    image: hertzg/tesseract-server:latest
    restart: unless-stopped

volumes:
  app_data:
  whisper_cache:
```

Each person can turn automatic transcription off in Settings, AI & search.
An audio note's menu has **Transcribe again** to redo one.

### Full

Adds Garage, which stores attachments in S3-compatible storage. It needs keys
in a `.env` file next to the Compose file. Create them once:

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

```yaml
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
    healthcheck:
      test: ["CMD", "curl", "-fsS", "http://localhost:9000/docs"]
      interval: 10s
      timeout: 5s
      retries: 10
      start_period: 90s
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

The repository has the same three setups as `docker-compose.yml`,
`docker-compose.simple.yml`, and `docker-compose.all.yml`. Those also pass every
optional setting from `.env` and add the documentation site on port `8123`:

```sh
docker compose -f docker-compose.simple.yml up -d
docker compose up -d docs
```

## Configuration

The defaults work for a local deployment. The Compose files read these
variables from `.env`:

| Variable | Purpose |
| --- | --- |
| `PUBLIC_URL` | Public browser URL and password-reset link base |
| `EMBED_URL` / `EMBED_MODEL` / `EMBED_API_KEY` | Optional OpenAI-compatible embeddings for semantic search |
| `LLM_BASE_URL` / `LLM_API_KEY` / `LLM_MODEL` | Optional server-managed AI provider |
| `LLM_LABELING` / `LLM_CHAT` / `LLM_WRITING` | Pin an AI feature on or off in every workspace |
| `SMTP_HOST` / `SMTP_USERNAME` / `SMTP_PASSWORD` | Optional email reminders and password reset |
| `OCR_LANGUAGES` | Tesseract languages in the simple and all stacks |
| `S3_ACCESS_KEY` / `S3_SECRET_KEY` / `GARAGE_*` | Garage keys, required by `docker-compose.all.yml` |

`ADDR`, `DB`, `UPLOADS`, `STORAGE`, `WHISPER_URL`, `OCR_URL`, and `S3_URL` are
set in the Compose files, not read from `.env`. Unset optional variables to
keep those features disabled. Secret values stay in
the server environment and are never returned to the client. See
[Set up Skippy](mkdocs-material/docs/setup.md) for the complete Compose and
environment-variable reference.

## Mobile installation

The iOS app is on the [App Store](https://apps.apple.com/us/app/skippy-notes/id6829535007).
Android needs more testers before a public release. Both apps can be installed
directly; direct iOS installs must be refreshed every seven days.

For local device builds, use the server address reachable from the device:

```sh
cd app
flutter pub get
flutter run -d <android-or-ios-device> \
  --dart-define=API_BASE=http://192.168.1.10:8787
```

Use `http://10.0.2.2:8787` for an Android emulator. A physical device needs
the host computer's LAN address, and the server must accept connections on
that network.

## Local development

Prerequisites are Rust 1.88+ and Flutter 3.44+ / Dart 3.12+.

```sh
cd backend
cargo run

cd ../app
flutter run -d chrome --dart-define=API_BASE=http://localhost:8787
```

For a single-binary web deployment, build the Flutter web client first. The
backend serves `app/build/web` when it contains `index.html`:

```sh
cd app && flutter build web --release
cd ../backend && cargo run
```

## Tests

```sh
cd backend && cargo test
cd backend && cargo clippy --all-targets -- -D warnings
cd app && flutter test
cd app && flutter analyze
```

## API overview

Authenticated JSON endpoints live under `/api`. The main groups are:

- `/auth`, `/workspaces`, `/notes`, `/labels`, `/stages`, and collections
- `/search`, `/chat`, `/settings`, `/unfurl`, and `/ws`
- `/notes/{id}/versions`, `/notes/{id}/attachments`, and item reminders
- `/health` and `/capabilities` for service status
- `/auth/me/avatar` and `/users/{id}/avatar` for profile pictures
- `/tokens` for personal access tokens, and `/mcp`, a Model Context Protocol
  server that AI assistants reach with one of those tokens

Attachments use signed, expiring URLs. Optional search, transcription, OCR,
and AI routes report unavailable services instead of preventing startup.
