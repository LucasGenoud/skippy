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
- Workspaces, collections, masonry, list, Kanban board, and calendar (journal) layouts
- Shared smart views, live sync, collaboration, version history, archive, and trash
- Offline edits with automatic synchronization when the connection returns
- Semantic search, optional transcription, OCR, and OpenAI-compatible AI tools
- Share-sheet intake, keyboard shortcuts, dark mode, exports, and home-screen widgets
- New notes from Siri, Shortcuts, Control Center and the Action Button on iOS,
  and from a quick-settings tile or the app icon's shortcuts on Android
- Import from Google Keep through a Google Takeout export
- An MCP server, so AI assistants such as Claude can search, read, and add to notes

## Docker deployment

Skippy is published as `ghcr.io/lucasgenoud/skippy:latest`. This setup runs
Skippy with Whisper, which turns recordings into text, and Tesseract, which
reads text in pictures so search can find it. Save it as `docker-compose.yml`
in a new folder:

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
    restart: unless-stopped

  tesseract:
    image: hertzg/tesseract-server:latest
    restart: unless-stopped

volumes:
  app_data:
  whisper_cache:
```

Then start it and open <http://localhost:8787>:

```sh
docker compose up -d
```

The first start waits for Whisper to load. Each person can turn automatic
transcription off in Settings, AI & search.

For Skippy alone, or with Garage for S3-compatible attachment storage, see
[Set up Skippy](mkdocs-material/docs/setup.md). The repository has all three as
`docker-compose.yml`, `docker-compose.simple.yml`, and `docker-compose.all.yml`.

## Configuration

The defaults work for a local deployment. Everything else is an environment
variable on the `server` service; the repository's Compose files read most of
them from `.env`. Leave one unset to keep its feature off.

| Category | Variables | Sets up |
| --- | --- | --- |
| Address and sign-in | `PUBLIC_URL`, `PASSWORD_LOGIN`, `OIDC_*` | Public address, password sign-in, single sign-on |
| AI provider | `LLM_*` | One provider for every user; labeling, chat, and writing switches |
| Semantic search | `EMBED_*` | OpenAI-compatible embeddings |
| Email | `SMTP_*` | Email reminders, password reset |
| Voice notes | `WHISPER_URL` | Transcription |
| Image text | `OCR_URL`, `OCR_LANGUAGES` | Searchable text in pictures |
| Attachment storage | `STORAGE`, `UPLOADS`, `S3_*`, `GARAGE_*` | Disk or S3 |
| Private network | `ALLOW_PRIVATE_USER_ENDPOINTS`, `UNFURL_ALLOW_PRIVATE`, `TELEGRAM_API` | What the server may connect to |
| Server | `ADDR`, `DB`, `WEB` | Paths and listen address |

Secret values stay in the server environment and are never returned to the
client. See [Environment variables](mkdocs-material/docs/setup.md#environment-variables)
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
