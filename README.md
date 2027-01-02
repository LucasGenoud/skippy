<p align="center">
  <img src="mkdocs-material/docs/assets/skippy-logo.svg" alt="" width="96">
</p>

<h1 align="center">Skippy</h1>

<p align="center">
  A self-hosted note-taking app with masonry and Kanban views.
</p>

<p align="center">
  <a href="https://skippy-notes.com">Open Skippy</a> ·
  <a href="https://docs.skippy-notes.com">Documentation</a> ·
  <a href="https://apps.apple.com/us/app/skippy-notes/id6829535007">App Store</a> ·
  <a href="https://github.com/LucasGenoud/skippy/releases/latest">Android APK</a>
</p>

<img src="mkdocs-material/docs/assets/screenshots/desktop-light-dark.webp" alt="The masonry view of Skippy, half in the light theme and half in the dark theme">

## Features

| | |
| --- | --- |
| **Write** | Text, Markdown, checklists, photos, voice notes, drawings, counters and habits |
| **Organize** | Workspaces, collections, labels, note links and templates |
| **View** | Masonry, Kanban board, list or calendar, in a light or dark theme |
| **Remember** | Time-based or location-based reminders |
| **Find** | Filters, saved searches and semantic search |
| **Work offline** | Read and edit without a connection, and sync later |
| **AI** | Chat with your notes, automatic labels, and access for assistants such as Claude |
| **Share** | Share a note, a workspace or a public link |

Skippy runs in the browser, on iPhone, on iPad and on Android. It is available in English and in French.

<img src="mkdocs-material/docs/assets/screenshots/readme-tour.webp" alt="A tour of Skippy: types of note, boards, calendar, note links, checklists, chat, search, reminders, the phone app and version history">

## Minimal install

You need [Docker](https://docs.docker.com/get-started/get-docker/) with Docker Compose.

1. Save this file as `docker-compose.yml` in a new folder:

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

2. Start Skippy:

    ```sh
    docker compose up -d
    ```

3. Open <http://localhost:8787> and create an account.

To see an example of each feature, select **Fill with demo items** when you create the account.

There are other Docker Compose examples in this repository:

| File | What it starts |
| --- | --- |
| [`docker-compose.simple.yml`](docker-compose.simple.yml) | Skippy, with voice transcription (Whisper) and image text recognition (Tesseract) |
| [`docker-compose.all.yml`](docker-compose.all.yml) | The same services, and S3 file storage (Garage) |

To use one of them, read [Install Skippy](https://docs.skippy-notes.com/setup/#files-in-the-repository).

## Next steps

| To do this | Read |
| --- | --- |
| Use a domain name and HTTPS | [Domain name and HTTPS](https://docs.skippy-notes.com/domain/) |
| Connect the phone app | [Phone and desktop apps](https://docs.skippy-notes.com/devices/) |
| Add AI, transcription or semantic search | [Set up AI services](https://docs.skippy-notes.com/services/) |
| Update Skippy | [Update and maintain](https://docs.skippy-notes.com/maintenance/) |
| Restore a backup | [Backups](https://docs.skippy-notes.com/backups/) |

## Help and license

To report a problem, [open an issue](https://github.com/LucasGenoud/skippy/issues).
For a security problem, follow the [security policy](SECURITY.md) instead.

Skippy is free software. Its license is the [GNU AGPL v3](LICENSE).
