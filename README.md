# Skippy

Skippy is a self-hosted notes app for the web, iOS, Android, macOS, and
Windows. It supports offline work, collaboration, and optional AI services.

<a href="https://apps.apple.com/us/app/skippy-notes/id6829535007"><img src="mkdocs-material/docs/assets/app-store-badge.svg" alt="Download on the App Store" height="40"></a>

The full documentation is at <https://docs.skippy-notes.com/>. To run it
locally:

```sh
docker compose up -d docs
```

Open <http://localhost:8123>. The app itself remains available at
<http://localhost:8787>.

## Screenshots

<a href="mkdocs-material/docs/assets/screenshots/desktop-notes.webp"><img src="mkdocs-material/docs/assets/screenshots/desktop-notes.webp" alt="Skippy's notes grid with checklists, Markdown, photos and a habit tracker"></a>

<img src="mkdocs-material/docs/assets/screenshots/readme-tour.webp" alt="A tour of Skippy: note kinds, boards, a journal calendar, note links, nested checklists, chat, search by meaning, reminders, the phone app and version history">

Each screenshot, with a caption, is in the
[documentation's tour](mkdocs-material/docs/index.md#tour). They show the demo
workspace: tick **Fill with demo items** when creating an account to get one.

## Features

- Text, Markdown, checklist, audio, drawing, counter/habit tracker, image, and attachment notes; a note that is just a link shows as a bookmark
- Nested checklists with up to three levels, reminders, labels, and links
- Links between notes: type `[[` to link one, and see what links back
- Workspaces, collections, masonry, list, Kanban board, and calendar (journal) layouts
- Shared smart views, live sync, collaboration, version history, archive, and trash
- Notes assigned to a person, shown by their picture and found with `assignee:me`
- Templates to start notes from, shared with the workspace
- Offline edits with automatic synchronization when the connection returns, and a side-by-side choice when two edits collide
- Search across every collection, and an All notes view of the whole workspace
- Reminders that repeat every few days, weeks, months or years, or start over when you are done; Done and Snooze on the notification itself on phones
- Semantic search, optional transcription, OCR, and OpenAI-compatible AI tools
- Share-sheet intake, keyboard shortcuts, dark mode, exports, and home-screen widgets
- English and French, chosen per account under Settings > Account
- New notes from Siri, Shortcuts, Control Center and the Action Button on iOS,
  and from a quick-settings tile or the app icon's shortcuts on Android
- Import from Google Keep through a Google Takeout export
- An MCP server, so AI assistants such as Claude can search, read, and manage notes

## Docker deployment

Skippy is published as `ghcr.io/lucasgenoud/skippy:latest`.

### Skippy alone

The smallest setup is one container with the API, the web app, and the
database. Save this as `docker-compose.yml` in a new folder:

```yaml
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

Then run `docker compose up -d` and open <http://localhost:8787>.

Transcription, search by meaning, text in pictures and AI are set up in the
app, under Settings, AI & search. Each account brings its own services, and
they run in the workspaces it owns; see
[Voice, search and AI](mkdocs-material/docs/services.md).

### With transcription and image text

To run Whisper and Tesseract yourself, for every account on the server:

The setup below is the repository's `docker-compose.simple.yml`. It runs:

| Service | Port | What it does |
| --- | --- | --- |
| `server` | 8787 | Skippy: the API, the web app, and the database |
| `whisper` | 127.0.0.1:9000 | Turns voice recordings into text |
| `tesseract` | 127.0.0.1:8884 | Reads text in pictures so search can find it |
| `docs` | 8123 | This documentation, served locally |

Save it as `docker-compose.yml` in a new folder:

```yaml
services:
  server:
    image: ghcr.io/lucasgenoud/skippy:latest
    ports:
      - "8787:8787"
    environment:
      FORCE_FLUTTER_WEB: ${FORCE_FLUTTER_WEB:-false}
      PUBLIC_URL: ${PUBLIC_URL:-}
      EMBED_URL: ${EMBED_URL:-}
      EMBED_MODEL: ${EMBED_MODEL:-bge-m3}
      EMBED_API_KEY: ${EMBED_API_KEY:-}
      TRANSCRIBE_URL: ${TRANSCRIBE_URL:-}
      TRANSCRIBE_MODEL: ${TRANSCRIBE_MODEL:-}
      TRANSCRIBE_API_KEY: ${TRANSCRIBE_API_KEY:-}
      TRANSCRIBE_IDLE_SLEEP: ${TRANSCRIBE_IDLE_SLEEP:-}
      WHISPER_URL: http://whisper:9000
      OCR_URL: http://tesseract:8884
      OCR_LANGUAGES: ${OCR_LANGUAGES:-eng}
      STORAGE: disk
      TRUSTED_SERVICE_HOSTS: ${TRUSTED_SERVICE_HOSTS:-}
      ALLOW_PRIVATE_USER_ENDPOINTS: ${ALLOW_PRIVATE_USER_ENDPOINTS:-}
      LLM_BASE_URL: ${LLM_BASE_URL:-}
      LLM_API_KEY: ${LLM_API_KEY:-}
      LLM_MODEL: ${LLM_MODEL:-}
      LLM_LABELING: ${LLM_LABELING:-}
      LLM_CHAT: ${LLM_CHAT:-}
      LLM_WRITING: ${LLM_WRITING:-}
      SMTP_HOST: ${SMTP_HOST:-}
      SMTP_PORT: ${SMTP_PORT:-}
      SMTP_SECURITY: ${SMTP_SECURITY:-}
      SMTP_USERNAME: ${SMTP_USERNAME:-}
      SMTP_PASSWORD: ${SMTP_PASSWORD:-}
      SMTP_FROM: ${SMTP_FROM:-}
      OIDC_ISSUER: ${OIDC_ISSUER:-}
      OIDC_CLIENT_ID: ${OIDC_CLIENT_ID:-}
      OIDC_CLIENT_SECRET: ${OIDC_CLIENT_SECRET:-}
      OIDC_NAME: ${OIDC_NAME:-}
      OIDC_SCOPES: ${OIDC_SCOPES:-}
      PASSWORD_LOGIN: ${PASSWORD_LOGIN:-}
      BACKUP_TIME: ${BACKUP_TIME:-}
      BACKUP_KEEP_DAILY: ${BACKUP_KEEP_DAILY:-}
      BACKUP_KEEP_WEEKLY: ${BACKUP_KEEP_WEEKLY:-}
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
    ports:
      - "127.0.0.1:9000:9000"
    environment:
      ASR_MODEL: base
      ASR_ENGINE: faster_whisper
    volumes:
      - whisper_cache:/root/.cache
    restart: unless-stopped

  tesseract:
    image: hertzg/tesseract-server:latest
    ports:
      - "127.0.0.1:8884:8884"
    restart: unless-stopped

  docs:
    image: ghcr.io/lucasgenoud/skippy-docs:latest
    ports:
      - "${DOCS_PORT:-8123}:8123"
    restart: unless-stopped

volumes:
  app_data:
  whisper_cache:
```

Then start it and open <http://localhost:8787>:

```sh
docker compose up -d
```

Create an account on the sign-in page; the first start waits a minute or two
for Whisper to load. Notes, accounts, and attachments live in the `app_data`
volume, so they survive updates and restarts. Each person can turn automatic
transcription off in Settings, AI & search, Voice transcription.

Every `${...}` value is optional and read from a `.env` file next to the
Compose file. For example, to serve
Skippy at a public address, read French and English in pictures, and add an
AI provider:

```dotenv
PUBLIC_URL=https://notes.example.com
OCR_LANGUAGES=fra+eng
LLM_BASE_URL=https://api.openai.com/v1
LLM_API_KEY=sk-...
LLM_MODEL=gpt-4o-mini
```

### Common commands

| Task | Command |
| --- | --- |
| Update | `docker compose pull`, then `docker compose up -d` |
| Stop | `docker compose down` (your data is kept) |
| See the logs | `docker compose logs -f server` |
| Apply a change to `.env` | `docker compose up -d` |

Skippy backs everything up each night to the `backups` folder next to the
Compose file. Copy that folder somewhere else too; see
[Backups](mkdocs-material/docs/backups.md) to restore one.

For Garage and S3-compatible attachment storage, see
[Attachments in S3 or Garage](mkdocs-material/docs/storage.md). The repository has all three as
`docker-compose.yml`, `docker-compose.simple.yml`, and `docker-compose.all.yml`.

## Configuration

The defaults work for a local deployment. Everything else is an environment
variable on the `server` service; the repository's Compose files read most of
them from `.env`. The search, voice and image text ones set a default for the
whole server, which an account can replace with its own service in the app.

| Category | Variables | Sets up |
| --- | --- | --- |
| Address and sign-in | `PUBLIC_URL`, `PASSWORD_LOGIN`, `OIDC_*` | Public address, password sign-in, single sign-on |
| AI provider | `LLM_*` | One provider for every user; labeling, chat, and writing switches |
| Semantic search | `EMBED_*` | OpenAI-compatible embeddings |
| Email | `SMTP_*` | Email reminders, password reset |
| Voice notes | `WHISPER_URL`, `TRANSCRIBE_*` | Transcription |
| Image text | `OCR_URL`, `OCR_LANGUAGES` | Searchable text in pictures |
| Attachment storage | `STORAGE`, `UPLOADS`, `S3_*`, `GARAGE_*` | Disk or S3 |
| Backups | `BACKUP_*` | Nightly backups |
| Private network | `TRUSTED_SERVICE_HOSTS`, `ALLOW_PRIVATE_USER_ENDPOINTS`, `UNFURL_ALLOW_PRIVATE`, `TELEGRAM_API` | What the server may connect to |
| Server | `ADDR`, `DB`, `WEB` | Paths and listen address |

Secret values stay in the server environment and are never returned to the
client. See [Configuration](mkdocs-material/docs/configuration.md)
for every variable, its default, and whether `.env` sets it.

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

The Docker image serves the Next.js client at the site root. To serve the
Flutter web client instead, set `FORCE_FLUTTER_WEB=true` in the server environment
or in the Compose `.env` file.

To build and serve the Next.js client locally with the Rust backend:

```sh
cd web && npm ci && npm run build
cd ../backend && cargo run
```

The backend looks for `web/out` first and falls back to `app/build/web` if
only the Flutter bundle is available.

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
- `/services/test` to try a transcription, search, or image text service
- `/notes/{id}/versions`, `/notes/{id}/attachments`, and item reminders
- `/health` and `/capabilities` for service status
- `/auth/me/avatar` and `/users/{id}/avatar` for profile pictures
- `/tokens` for personal access tokens, and `/mcp`, a Model Context Protocol
  server that AI assistants reach with one of those tokens

Attachments use signed, expiring URLs. Optional search, transcription, OCR,
and AI routes report unavailable services instead of preventing startup.
