# Set up Skippy

Skippy runs in Docker. There are three Compose files to choose from. Each one
works on its own, so you only need the one that matches what you want.

| Setup | File | What runs | `.env` file |
| --- | --- | --- | --- |
| [Basic](#basic) | `docker-compose.yml` | Skippy | Not needed |
| [Voice and image text](#voice-and-image-text) | `docker-compose.simple.yml` | Skippy, Whisper, Tesseract | Not needed |
| [Full](#full) | `docker-compose.all.yml` | Skippy, Whisper, Tesseract, Garage | Required |

- **Whisper** turns voice notes into text.
- **Tesseract** reads the text in images, so you can search for it.
- **Garage** stores attachments in S3-compatible storage instead of in the
  Skippy volume.

Each setup below shows a short Compose file you can copy as it is. The files
in the repository are the same, but also read optional settings from a `.env`
file. See [Environment variables](#environment-variables) for every setting.

Once Skippy is running, open <http://localhost:8787> and create an account.
From another device, use port 8787 on your server's address.

## Basic

Save this as `docker-compose.yml` in a new folder:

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

Then start Skippy:

```sh
docker compose up -d
```

Or download the repository's file instead:

```sh
mkdir skippy && cd skippy
curl -fsSLO https://raw.githubusercontent.com/LucasGenoud/skippy/main/docker-compose.yml
docker compose -f docker-compose.yml up -d server
```

Notes and attachments are saved in the `app_data` volume. They are kept when
the container restarts or updates. Skippy also backs them up every night to
the `backups` folder next to the Compose file; see [Backups](#backups).

## Voice and image text

This setup adds Whisper and Tesseract. Both are already connected to Skippy,
so there is nothing to configure.

Save this as `docker-compose.yml` in a new folder:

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

Then start it:

```sh
docker compose up -d
```

Or download the repository's file instead:

```sh
mkdir skippy && cd skippy
curl -fsSLO https://raw.githubusercontent.com/LucasGenoud/skippy/main/docker-compose.simple.yml
docker compose -f docker-compose.simple.yml up -d server whisper tesseract
```

On the first start, Skippy waits for Whisper to be ready. This can take a
minute or two, longer with a large model.

Tesseract reads English by default. To read other languages, change
`OCR_LANGUAGES`, for example to `fra+eng`. With the repository's file, set it
in a `.env` file next to the Compose file instead:

```dotenv title=".env"
OCR_LANGUAGES=fra+eng
```

See [Voice notes](#voice-notes) for how transcription behaves in the app.

## Full

This setup adds Garage to store attachments. Notes stay in Skippy's database
in `app_data`; only attachments go to Garage.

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

## Voice notes

With transcription set up, each new recording is transcribed on its own. The note
shows "Transcribing" until the text arrives.

- To stop this for your own recordings, open Settings, then AI & search, and
  turn off **Transcribe recordings**. Each person chooses for themselves.
- To transcribe a recording again, open the note, open its menu, and choose
  **Transcribe again**. This replaces the transcript.
- If a transcription fails, the note shows **Retry**.

If the transcription service is still starting when Skippy starts, Skippy
waits for it and uses it once it answers. A recording made before then fails and can be retried.

## Everyday commands

Replace `<file>` with the Compose file you use.

| Task | Command |
| --- | --- |
| Update | `docker compose -f <file> pull`, then run your start command again |
| Stop | `docker compose -f <file> down` (your data is kept) |
| See the logs | `docker compose -f <file> logs -f server` |
| Apply a change to `.env` | Run your start command again |

## Backups

Every night at 03:00, Skippy saves everything on the server, for every
account, in the `backups` folder next to your Compose file:

- one `skippy-<date>-<time>Z.db` file per night, with all the notes, accounts
  and settings
- an `attachments` folder, shared by every backup, so each file is stored once

It keeps the last 7 days and the last 4 weeks. A backup missed while Skippy
was off runs when it starts. Failures are in the server's logs.

!!! warning "Copy the folder somewhere else too"

    The folder is on the same machine as Skippy, so it does not survive a
    dead disk. Sync it to another machine or a cloud drive. It is not
    encrypted and holds your notes and any saved API keys, so keep it private.

If your Compose file is older than this feature, add the `./backups` line to
the `server` service, then run your start command again:

```yaml
    volumes:
      - app_data:/data
      - ./backups:/backups
```

### Restore a backup

Replace `<file>` with the Compose file you use.

1. Stop Skippy:

    ```sh
    docker compose -f <file> stop server
    ```

2. List the backups:

    ```sh
    docker compose -f <file> run --rm server /app/sticky-notes-server restore
    ```

3. Restore one by its name, or `latest` for the newest:

    ```sh
    docker compose -f <file> run --rm server /app/sticky-notes-server restore latest
    ```

4. Run your start command again.

The database it replaces is kept beside the restored one in the `app_data`
volume, named `sticky_notes.db.before-restore-...`. Everything goes back to
how it was that night, passwords and sign-ins included.

To move to a new machine, copy the `backups` folder and the Compose file
there, with `.env` if you have one, then follow steps 3 and 4.

## Switch to another setup

Keep every setup in the same folder. All three files use the same `app_data`
volume, so your notes and account come with you.

1. Stop the current setup with `docker compose -f <file> down`.
2. Download the new file and start it as shown in its section.

!!! warning "Attachments do not move to or from Garage"

    Basic and Voice and image text store attachments in `app_data`. Full
    stores them in Garage. Skippy does not copy files from one to the other,
    so after a switch, files uploaded before it no longer open. Pick Full
    before you upload files if you want Garage.

## Environment variables

Skippy is configured only through environment variables on the `server`
service. All of them are optional. Leave one out and its feature stays off,
or each user sets it up in the app.

| Category | Variables | Sets up |
| --- | --- | --- |
| [Address and sign-in](#address-and-sign-in) | `PUBLIC_URL`, `PASSWORD_LOGIN`, `OIDC_*` | Public address, password sign-in, single sign-on |
| [AI provider](#ai-provider) | `LLM_*` | Labeling, notes chat, AI writing |
| [Semantic search](#semantic-search) | `EMBED_*` | Search by meaning |
| [Email](#email) | `SMTP_*` | Email reminders, password reset emails |
| [Voice notes](#voice-notes-transcription) | `WHISPER_URL`, `TRANSCRIBE_*` | Transcription |
| [Image text](#image-text-tesseract) | `OCR_URL`, `OCR_LANGUAGES` | Searchable text in pictures |
| [Attachment storage](#attachment-storage) | `STORAGE`, `UPLOADS`, `S3_*`, `GARAGE_*` | Where files are kept |
| [Backups](#backup-settings) | `BACKUP_*` | Nightly backups |
| [Private network](#private-network) | `ALLOW_PRIVATE_USER_ENDPOINTS`, `UNFURL_ALLOW_PRIVATE`, `TELEGRAM_API` | What Skippy may connect to |
| [Server](#server) | `ADDR`, `DB`, `WEB` | Paths and listen address |
| [Documentation site](#documentation-site-port) | `DOCS_PORT` | Port of the local docs |

### How to set them

**With a Compose file from the repository**, put the variables in a `.env`
file next to it. The file reads only the variables marked **Yes** in the
`.env` column below. The others are fixed in the Compose file; to change one,
edit the `environment:` section of the service.

```dotenv title=".env"
PUBLIC_URL=https://notes.example.com
LLM_BASE_URL=https://api.openai.com/v1
LLM_API_KEY=sk-...
LLM_MODEL=gpt-5-mini
```

**With a Compose file copied from this page**, add the variables under
`environment:` on the `server` service. The short files do not read `.env`.

```yaml
services:
  server:
    environment:
      PUBLIC_URL: https://notes.example.com
```

After a change, run your start command again. A switch takes `true` or
`false`.

### Address and sign-in

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `PUBLIC_URL` | The address people use to reach Skippy, such as `https://notes.example.com`. Needed behind a reverse proxy, for password reset links, and for single sign-on. Browsers may then call the API only from this address. | Unset | Yes |
| `PASSWORD_LOGIN` | `false` turns off password sign-in, registration and password reset, so single sign-on is the only way in. Skippy does not start with it off and no provider set. | `true` | Yes |
| `OIDC_ISSUER` | Issuer URL of your OpenID Connect provider. | Unset | Yes |
| `OIDC_CLIENT_ID` | Client ID from the provider. | Unset | Yes |
| `OIDC_CLIENT_SECRET` | Client secret from the provider. It stays on the server. | Unset | Yes |
| `OIDC_NAME` | Name on the sign-in button, as in "Continue with Authentik". | `SSO` | Yes |
| `OIDC_SCOPES` | Scopes requested from the provider. | `openid email profile` | Yes |

Set `OIDC_ISSUER`, `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET` together. With
only some of them, Skippy does not start. See
[Single sign-on](#single-sign-on).

### AI provider

Runs automatic labeling, notes chat, and AI writing. Without these
variables, each user sets up their own provider in Settings, AI & search.
Each one you set applies to every user, who can no longer change it and
never sees the key. See [AI in a workspace](#ai-in-a-workspace).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `LLM_BASE_URL` | Address of an OpenAI-compatible API, including its version, such as `https://api.openai.com/v1` or `http://ollama:11434/v1`. | Unset | Yes |
| `LLM_API_KEY` | Key for that API, if it needs one. Ignored unless `LLM_BASE_URL` is set. | Unset | Yes |
| `LLM_MODEL` | Model name, such as `gpt-5-mini` or `llama3.1`. | Unset | Yes |
| `LLM_LABELING` | Automatic labeling on or off in every workspace. | Unset: each workspace owner decides | Yes |
| `LLM_CHAT` | Notes chat on or off in every workspace. | Unset: each workspace owner decides | Yes |
| `LLM_WRITING` | AI writing and rewrites on or off in every workspace. | Unset: each workspace owner decides | Yes |

`LLM_BASE_URL` may be on your private network, such as an Ollama container
or a machine on your LAN.

### Semantic search

Lets people search notes by meaning, not only by words. None of the setups
includes an embeddings service; Ollama with `bge-m3` works.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `EMBED_URL` | Address of an OpenAI-compatible embeddings API, including its version, such as `http://ollama:11434/v1`. Turns semantic search on. | Unset | Yes |
| `EMBED_MODEL` | Embedding model. Changing it re-indexes every note on the next start. | `bge-m3` | Yes |
| `EMBED_API_KEY` | Key for that API, if it needs one. | Unset | Yes |

### Email

One mail server for the whole server, used for email reminders and password
reset emails. Users then only enter their own address. Without it, password
reset is off, and each user can enter a mail server of their own for
reminders.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `SMTP_HOST` | Mail server, such as `smtp.example.com`. | Unset | Yes |
| `SMTP_SECURITY` | `tls`, `starttls`, or `none`. | `tls` | Yes |
| `SMTP_PORT` | Port, only when it is not the usual one. | 465 for `tls`, 587 for `starttls`, 25 for `none` | Yes |
| `SMTP_USERNAME` | Sign-in name for the mail server. | Unset | Yes |
| `SMTP_PASSWORD` | Password for the mail server. It stays on the server. Ignored unless `SMTP_HOST` is set. | Unset | Yes |
| `SMTP_FROM` | Sender address. | `SMTP_USERNAME` | Yes |

`SMTP_HOST` may be on your private network.

### Voice notes (transcription)

Skippy talks to one of two kinds of speech service:

- **Whisper** through `WHISPER_URL`, the Whisper web service in Voice and
  image text and Full. It runs on a CPU or a GPU.
- **Any OpenAI-compatible transcription API** through `TRANSCRIBE_URL`, such
  as Cohere Transcribe served by vLLM, or a hosted service.

When both are set, `TRANSCRIBE_URL` is used.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `WHISPER_URL` | Address of the Whisper service. Turns transcription on. Skippy keeps trying if Whisper is not ready at startup. | Unset; Voice and image text and Full use `http://whisper:9000` | No |
| `TRANSCRIBE_URL` | Address of an OpenAI-compatible transcription API, including its version, such as `http://transcribe:8000/v1`. Turns transcription on and replaces Whisper. | Unset | Yes |
| `TRANSCRIBE_MODEL` | Model name to request. Required with `TRANSCRIBE_URL`. | Unset | Yes |
| `TRANSCRIBE_API_KEY` | Key for that API, if it needs one. | Unset | Yes |
| `TRANSCRIBE_IDLE_SLEEP` | Seconds without a recording before Skippy puts a vLLM server to sleep, freeing its GPU memory. The next recording wakes it. Needs vLLM's sleep mode; see [Cohere Transcribe on a GPU](#cohere-transcribe-on-a-gpu). | Unset: the model stays loaded | Yes |

To pick a Whisper model or use a GPU, see
[Whisper model and GPU](#whisper-model-and-gpu). To use Cohere Transcribe
instead, see [Cohere Transcribe on a GPU](#cohere-transcribe-on-a-gpu).

### Image text (Tesseract)

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `OCR_URL` | Address of the Tesseract service. Turns image text on. | Unset; Voice and image text and Full use `http://tesseract:8884` | No |
| `OCR_LANGUAGES` | Languages to read, joined with `+`, such as `fra+eng`. | `eng` | Yes |

### Attachment storage

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `STORAGE` | Where attachments go: `disk` or `s3`. | `disk`; Full uses `s3` | No |
| `UPLOADS` | Attachment folder when `STORAGE` is `disk`. | `/data/uploads` | No |
| `S3_URL` | S3 endpoint. Required with `s3`. | Full uses `http://garage:3900` | No |
| `S3_ACCESS_KEY` | S3 access key. Required with `s3`. | Unset | Yes |
| `S3_SECRET_KEY` | S3 secret key. Required with `s3`. | Unset | Yes |
| `S3_REGION` | S3 region. | `garage` | No |
| `S3_BUCKET_PREFIX` | Attachments go in the bucket `<prefix>attachments`. | `sticky-notes-` | No |

With `s3`, Skippy does not start if `S3_URL`, `S3_ACCESS_KEY` or
`S3_SECRET_KEY` is missing.

In Full, these are set on the `garage` service. Step 2 of [Full](#full)
writes the first three.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `GARAGE_RPC_SECRET` | Secret Garage uses internally. | Unset | Yes |
| `GARAGE_DEFAULT_ACCESS_KEY` | Access key Garage creates. Must equal `S3_ACCESS_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_SECRET_KEY` | Secret key Garage creates. Must equal `S3_SECRET_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_BUCKET` | Bucket Garage creates. Must be `<S3_BUCKET_PREFIX>attachments`. | `sticky-notes-attachments` | No |

### Backup settings

See [Backups](#backups).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `BACKUP_TIME` | When to back up each day, such as `03:00`, or `off`. On the server's clock, which is UTC in Docker. | `03:00` | Yes |
| `BACKUP_KEEP_DAILY` | How many daily backups to keep. | `7` | Yes |
| `BACKUP_KEEP_WEEKLY` | How many weekly backups to keep. | `4` | Yes |
| `BACKUP_DIR` | Backup folder. It must already exist. Outside Docker there is none until you set it, and backups are off. | `/backups` | No |

### Private network

By default, Skippy refuses to connect to addresses on your private network
for an address a user entered or a link in a note, so nobody can use it to
reach machines behind your firewall. Addresses you set yourself, in
`LLM_BASE_URL` and `SMTP_HOST`, are always allowed.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `ALLOW_PRIVATE_USER_ENDPOINTS` | `true` lets users point their own AI provider, ntfy, or mail server at hosts on your private network. | Off | Yes |
| `UNFURL_ALLOW_PRIVATE` | `true` allows link previews of hosts on your private network. | Off | No |
| `TELEGRAM_API` | Telegram Bot API address, for a self-hosted Bot API server. | `https://api.telegram.org` | No |

### Server

The server serves Next.js at the site root when its build is available. Set
`FORCE_FLUTTER_WEB=true` to serve the Flutter web client at the same address.
Existing `/web` links redirect to the site root or corresponding path.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `ADDR` | Address the server listens on inside the container. | `0.0.0.0:8787` | No |
| `DB` | Database file. | `/data/sticky_notes.db` | No |
| `WEB` | Flutter web build folder. | `/app/web` | No |
| `WEB_NEXT` | Next.js static export folder, built for the site root. | `/app/web-next` | No |
| `FORCE_FLUTTER_WEB` | Use Flutter for the web app. | `false` | Yes |

### Documentation site port

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `DOCS_PORT` | Port of the `docs` service on your machine. | `8123` | Yes |

## Single sign-on

Skippy can sign people in through one OpenID Connect provider, such as
Authentik, Authelia, Keycloak, Pocket ID, Google, or Microsoft Entra ID.

1. Set `PUBLIC_URL`. Single sign-on needs it.
2. At the provider, create a confidential client with this redirect URI:
   `https://notes.example.com/api/auth/sso/callback`, using your `PUBLIC_URL`.
3. Put the provider's issuer URL, the client ID, and the client secret in
   `OIDC_ISSUER`, `OIDC_CLIENT_ID`, and `OIDC_CLIENT_SECRET`, then start Skippy
   again.

The sign-in screen then shows a "Continue with" button, in the web app and in
the apps.

- The first sign-in creates an account with the name and email the provider
  shares.
- If an account already uses that email, Skippy signs into it only when the
  provider marks the email as verified. Linking them removes the account's
  password and signs it out everywhere else, including access tokens.
- After the first sign-in, the account follows the provider's user ID, so a
  changed email at the provider keeps the same account.
- An account created by single sign-on has no password. Its email is managed
  at the provider.

Set `PASSWORD_LOGIN=false` to make single sign-on the only way in. Skippy
refuses to start with password sign-in off and no provider set.

## Install on a device

These commands install Skippy directly from a development machine. They do not
publish it to an app store. On iPhone or iPad, you can also get Skippy from the
[App Store](https://apps.apple.com/us/app/skippy-notes/id6829535007).

### Android

Enable USB debugging, connect the device, then run:

```sh
cd app
flutter devices
flutter run --release -d <android-device-id>
```

### iPhone or iPad

Use macOS with Xcode, enable Developer Mode on the device, and select your
Apple signing team in `app/ios/Runner.xcworkspace`. Then connect the device:

```sh
cd app
flutter devices
flutter run --release -d <ios-device-id>
```

An app installed with a free Apple developer account needs refreshing every
seven days.

## AI in a workspace

Automatic labeling, notes chat, and AI note editing run on the AI provider
of the workspace's owner, for everyone in the workspace. Members do not need
a provider of their own, and never see the owner's key.

1. Open Settings, then AI & search, and set up **AI provider**. Any
   OpenAI-compatible API works, including Ollama.
2. Every workspace you own now has AI. To turn it off, or to turn off one
   feature, open the workspace's settings and use the switches under AI.

Only the owner can change these switches. A server can also pin a feature on
or off for every workspace with `LLM_LABELING`, `LLM_CHAT`, or
`LLM_WRITING`.

### What chat reads

The line above the message field says which notes the next answer draws on.
Select it to switch between the open collection, the open workspace, and all
workspaces. Each answer also names the place it searched.

With **All workspaces**, chat runs on the AI provider of your own default
workspace, so notes from workspaces shared with you are sent there. It skips
any workspace whose owner turned off chat.

## Connect an AI assistant

Skippy includes a Model Context Protocol (MCP) server, so an assistant such
as Claude can search and read your notes and, if you allow it, change them.
Each token has one of three levels:

| Level | What the assistant may do |
| --- | --- |
| **Read only** | Search, list, and read notes |
| **Read and write** | Also create notes, add to them, and edit them |
| **Full control** | Also archive, move, delete, and restore notes |

Deleting moves a note to the trash, as in the app. No level shares notes or
empties the trash. Trashing, restoring, and moving a note to another
workspace stay with the workspace's owner, as they do in the app.

1. In Skippy, open Settings, then AI & search, and choose **New token**
   under Assistant access (MCP).
2. Name the token, then choose what it may do and which workspaces it
   reaches.
3. Copy the token. It is shown once.

To change a token's level or workspaces later, use **Change access** beside
it in the same section (on a phone, tap the token). The assistant keeps the
same token.

For Claude Code, the dialog shows a ready command:

```sh
claude mcp add --transport http skippy https://notes.example.com/api/mcp --header "Authorization: Bearer skp_..."
```

Any other MCP client connects to `https://<your server>/api/mcp` over
Streamable HTTP with the header `Authorization: Bearer <token>`. Revoke a
token in the same Settings section; resetting your password revokes all of
them.

A token reaches every workspace you belong to, including ones you join
later, or only those you tick under **Where**, so an assistant for work never sees your
personal notes. Either way it skips a workspace whose owner turned off
**Assistant access (MCP)** in its settings. A limited token is
revoked once the last of its workspaces is deleted.

## Documentation site

Every Compose file can also run a local copy of these docs. Start the `docs`
service with the same file, for example:

```sh
docker compose -f docker-compose.simple.yml up -d docs
```

Then open <http://localhost:8123>. To use another port, set `DOCS_PORT` in
`.env`.

## Whisper model and GPU

The `whisper` service uses the `base` speech model, set by `ASR_MODEL`. A
larger model such as `small` is more accurate but slower and uses more memory.
Without a GPU, `large-v3` can take minutes per recording.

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

To free memory when nobody records, set `MODEL_IDLE_TIMEOUT` on the
`whisper` service. Whisper then unloads the model after that many seconds
without a request and loads it again for the next one:

```yaml
  whisper:
    environment:
      MODEL_IDLE_TIMEOUT: 120
```

The Whisper image checks its own health and allows five minutes to start.
The first start downloads the model, which can take longer for a large one.
To allow more time, add this to the `whisper` service:

```yaml
    healthcheck:
      start_period: 20m
```

## Cohere Transcribe on a GPU

[Cohere Transcribe 2 Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano)
is a speech model that replaces Whisper when you have an NVIDIA GPU. It is
small (about 1 GB), fast, and handles 14 languages, French among them.
vLLM serves it with an OpenAI-compatible API, which Skippy reaches through
`TRANSCRIBE_URL`. It needs a GPU and the NVIDIA Container Toolkit; without
one, keep Whisper.

This setup is Voice and image text with Cohere Transcribe in place of
Whisper. Save it as `docker-compose.yml` in a new folder:

```yaml title="docker-compose.yml"
services:
  server:
    image: ghcr.io/lucasgenoud/skippy:latest
    ports:
      - "8787:8787"
    environment:
      TRANSCRIBE_URL: http://transcribe:8000/v1
      TRANSCRIBE_MODEL: cohere
      TRANSCRIBE_IDLE_SLEEP: 120
      OCR_URL: http://tesseract:8884
      OCR_LANGUAGES: eng
    volumes:
      - app_data:/data
      - ./backups:/backups
    depends_on:
      transcribe:
        condition: service_healthy
      tesseract:
        condition: service_started
    restart: unless-stopped

  transcribe:
    image: vllm/vllm-openai:cohere-asr-v2
    command:
      - CohereLabs/cohere-transcribe-2.0-nano-vllm
      - --served-model-name=cohere
      - --trust-remote-code
      - --gpu-memory-utilization=0.3
      - --enable-sleep-mode
    environment:
      VLLM_SERVER_DEV_MODE: "1"
    ipc: host
    volumes:
      - transcribe_cache:/root/.cache/huggingface
    healthcheck:
      test: ["CMD", "python3", "-c", "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"]
      interval: 30s
      start_period: 20m
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
    restart: unless-stopped

  tesseract:
    image: hertzg/tesseract-server:latest
    restart: unless-stopped

volumes:
  app_data:
  transcribe_cache:
```

Then start it:

```sh
docker compose up -d
```

The first start downloads the model and prepares it for the GPU, which takes
a few minutes. Skippy waits until it is ready.

### Free the GPU when idle

vLLM keeps the model in GPU memory for as long as it runs. With
`TRANSCRIBE_IDLE_SLEEP: 120`, Skippy puts it to sleep after two minutes
without a recording: the model moves to ordinary memory (about 1 GB for the
nano model) and the GPU is almost free again. The next recording wakes it
first, which delays that transcription a little. Remove the variable
to keep the model loaded.

Sleep needs the two settings in the `transcribe` service above,
`--enable-sleep-mode` and `VLLM_SERVER_DEV_MODE: "1"`. The second turns on
vLLM's control endpoints, so do not publish the `transcribe` port outside
the Compose network.

### GPU memory

`--gpu-memory-utilization` is the share of GPU memory vLLM reserves. The nano
model needs little, so `0.3` leaves room for other services on the same GPU,
such as a local LLM. If vLLM stops at startup saying there is not enough
memory for the cache, raise it.

### Larger model

For better accuracy on recordings that mix languages, use the larger model:
replace `CohereLabs/cohere-transcribe-2.0-nano-vllm` with
`CohereLabs/cohere-transcribe-2.0-vllm`. It needs more GPU memory, so raise
`--gpu-memory-utilization` too.

### With a Compose file from the repository

Copy the `transcribe` service and the `transcribe_cache` volume above into
the file, and under the `server` service's `depends_on`, replace `whisper`
with `transcribe`. Then point Skippy at it in `.env`, and start `transcribe`
in place of `whisper`:

```sh
docker compose -f docker-compose.simple.yml up -d server transcribe tesseract
```

```dotenv title=".env"
TRANSCRIBE_URL=http://transcribe:8000/v1
TRANSCRIBE_MODEL=cohere
TRANSCRIBE_IDLE_SLEEP=120
```
