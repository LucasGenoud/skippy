# Configuration

Skippy works without these settings. Use them for things that you cannot set in
the app, or to set something for all accounts.

Each setting is an environment variable of the `server` service.

## How to set a variable

=== "Compose file from this documentation"

    Add the variable below `environment:` in the `server` service:

    ```yaml title="docker-compose.yml"
    services:
      server:
        environment:
          PUBLIC_URL: https://notes.example.com
    ```

=== "Compose file from the repository"

    Add the variable to a `.env` file next to the Compose file:

    ```dotenv title=".env"
    PUBLIC_URL=https://notes.example.com
    ```

    This works for the variables that show **Yes** in the `.env` column. For the
    others, change the `environment:` section of the Compose file.

Then apply the change:

```sh
docker compose up -d
```

## Address and sign-in

For the steps, read [Domain name and HTTPS](domain.md) and
[Single sign-on](sso.md).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `PUBLIC_URL` | The address people use to reach Skippy, such as `https://notes.example.com`. Necessary for a reverse proxy, password reset and single sign-on. Browsers can then use Skippy only from this address. | Unset | Yes |
| `PASSWORD_LOGIN` | `false` permits only single sign-on. It stops password sign-in, registration and password reset. Skippy does not start if it is `false` and there is no provider. | `true` | Yes |
| `REGISTRATION` | `false` stops people from creating an account with a password. People who have an account can still sign in. Single sign-on can still create accounts. | `true` | Yes |
| `OIDC_ISSUER` | Issuer URL of your OpenID Connect provider. | Unset | Yes |
| `OIDC_CLIENT_ID` | Client ID from the provider. | Unset | Yes |
| `OIDC_CLIENT_SECRET` | Client secret from the provider. | Unset | Yes |
| `OIDC_NAME` | Name on the sign-in button, as in "Continue with Authentik". | `SSO` | Yes |
| `OIDC_SCOPES` | Scopes requested from the provider. | `openid email profile` | Yes |

Set `OIDC_ISSUER`, `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET` together. If one
of them is missing, Skippy does not start.

## AI provider

The AI provider runs chat, automatic labels and AI writing. If you do not set
these variables, each user can connect a provider in
[the app](services.md#connect-a-service).

Each variable that you set applies to all users. They cannot change it.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `LLM_BASE_URL` | Address of an OpenAI-compatible API, including its version, such as `https://api.openai.com/v1` or `http://ollama:11434/v1`. | Unset | Yes |
| `LLM_API_KEY` | Key for that API, if it needs one. Ignored unless `LLM_BASE_URL` is set. | Unset | Yes |
| `LLM_MODEL` | Model name, such as `gpt-5-mini` or `llama3.1`. | Unset | Yes |
| `LLM_LABELING` | Automatic labeling on or off in every workspace. | Unset: each workspace owner decides | Yes |
| `LLM_CHAT` | Notes chat on or off in every workspace. | Unset: each workspace owner decides | Yes |
| `LLM_WRITING` | AI writing and rewrites on or off in every workspace. | Unset: each workspace owner decides | Yes |

`LLM_BASE_URL` can be an address on your private network.

## Semantic search

These variables connect the service for semantic search. Users can replace it
with [their own service](services.md#connect-a-service).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `EMBED_URL` | Address of an OpenAI-compatible embeddings API, including its version, such as `http://ollama:11434/v1`. Turns semantic search on. | Unset | Yes |
| `EMBED_MODEL` | Embedding model. Changing it re-indexes, on the next start, every note that uses the server's service. | `bge-m3` | Yes |
| `EMBED_API_KEY` | Key for that API, if it needs one. | Unset | Yes |

## Voice notes (transcription)

These variables connect the transcription service. Users can replace it with
[their own service](services.md#connect-a-service).

- Use `WHISPER_URL` for [Whisper](whisper.md).
- Use `TRANSCRIBE_URL` for an OpenAI-compatible API, such as
  [Cohere Transcribe](cohere.md).

If you set the two, Skippy uses `TRANSCRIBE_URL`.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `WHISPER_URL` | Address of the Whisper service. Turns transcription on. | Unset; the simple and all files use `http://whisper:9000` | No |
| `TRANSCRIBE_URL` | Address of an OpenAI-compatible transcription API, including its version, such as `http://transcribe:8000/v1`. Turns transcription on and replaces Whisper. | Unset | Yes |
| `TRANSCRIBE_MODEL` | Model name. Necessary with `TRANSCRIBE_URL`. | Unset | Yes |
| `TRANSCRIBE_API_KEY` | Key for that API, if it needs one. | Unset | Yes |
| `TRANSCRIBE_IDLE_SLEEP` | Seconds without a recording before Skippy puts a vLLM server to sleep. Read [Release the GPU](cohere.md#release-the-gpu). | Unset: the model stays loaded | Yes |

## Image text (Tesseract)

These variables connect the service that reads the text in pictures. Users can
replace it with [their own service](services.md#connect-a-service).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `OCR_URL` | Address of the Tesseract service. Turns image text on. | Unset; the simple and all files use `http://tesseract:8884` | No |
| `OCR_LANGUAGES` | Languages to read, joined with `+`, such as `fra+eng`. | `eng` | Yes |

## Email

These variables set one mail server for all users. Skippy uses it for email
reminders and password reset. Users then enter only their own address.

Without a mail server, users cannot reset their password. For reminders, each
user can enter their own mail server.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `SMTP_HOST` | Mail server, such as `smtp.example.com`. | Unset | Yes |
| `SMTP_SECURITY` | `tls`, `starttls`, or `none`. | `tls` | Yes |
| `SMTP_PORT` | Port, only when it is not the usual one. | 465 for `tls`, 587 for `starttls`, 25 for `none` | Yes |
| `SMTP_USERNAME` | Sign-in name for the mail server. | Unset | Yes |
| `SMTP_PASSWORD` | Password for the mail server. Ignored unless `SMTP_HOST` is set. | Unset | Yes |
| `SMTP_FROM` | Sender address. | `SMTP_USERNAME` | Yes |

`SMTP_HOST` can be an address on your private network.

Before this server sends reminders to an address, the user must confirm the
address with a code. Skippy sends the code to the address.

## Attachment storage

For the steps, read [S3 or Garage storage](storage.md).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `STORAGE` | Where attachments go: `disk` or `s3`. | `disk`; the all file uses `s3` | No |
| `UPLOADS` | Attachment folder when `STORAGE` is `disk`. | `/data/uploads` | No |
| `S3_URL` | S3 endpoint. Required with `s3`. | The all file uses `http://garage:3900` | No |
| `S3_ACCESS_KEY` | S3 access key. Required with `s3`. | Unset | Yes |
| `S3_SECRET_KEY` | S3 secret key. Required with `s3`. | Unset | Yes |
| `S3_REGION` | S3 region. | `garage` | No |
| `S3_BUCKET_PREFIX` | Attachments go in the bucket `<prefix>attachments`. | `sticky-notes-` | No |

If `STORAGE` is `s3` and one of the required variables is missing, Skippy does
not start.

These variables are for the `garage` service:

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `GARAGE_RPC_SECRET` | Secret Garage uses internally. | Unset | Yes |
| `GARAGE_DEFAULT_ACCESS_KEY` | Access key Garage creates. Must equal `S3_ACCESS_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_SECRET_KEY` | Secret key Garage creates. Must equal `S3_SECRET_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_BUCKET` | Bucket Garage creates. Must be `<S3_BUCKET_PREFIX>attachments`. | `sticky-notes-attachments` | No |

## Backup settings

For the steps, read [Backups](backups.md).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `BACKUP_TIME` | Time of the daily backup, such as `03:00`, or `off`. In Docker, the time is in UTC. | `03:00` | Yes |
| `BACKUP_KEEP_DAILY` | How many daily backups to keep. | `7` | Yes |
| `BACKUP_KEEP_WEEKLY` | How many weekly backups to keep. | `4` | Yes |
| `BACKUP_DIR` | Backup folder. It must exist. | `/backups` | No |

## Private network

Skippy blocks private addresses that users enter, and links to private addresses
in notes. It permits the addresses that you set in the variables on this page.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `TRUSTED_SERVICE_HOSTS` | Private hosts that users may enter for their own services, AI provider, ntfy, or mail server, separated by commas, such as `ollama:11434, 192.168.1.20`. Without a port, every port of the host is allowed. | Unset | Yes |
| `ALLOW_PRIVATE_USER_ENDPOINTS` | `true` lets users enter any host on your private network. `TRUSTED_SERVICE_HOSTS` is safer. | Off | Yes |
| `UNFURL_ALLOW_PRIVATE` | `true` allows link previews of hosts on your private network. | Off | No |
| `TELEGRAM_API` | Telegram Bot API address, for a self-hosted Bot API server. | `https://api.telegram.org` | No |

## Server

The default values are correct for Docker.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `ADDR` | Address the server listens on inside the container. | `0.0.0.0:8787` | No |
| `DB` | Database file. | `/data/sticky_notes.db` | No |
| `WEB` | Flutter web build folder. | `/app/web` | No |
| `WEB_NEXT` | Next.js static export folder, built for the site root. | `/app/web-next` | No |
| `FORCE_FLUTTER_WEB` | `true` shows the Flutter web app in place of the usual one. | `false` | Yes |

## Local documentation

This variable is for the `docs` service in the Compose files from the repository.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `DOCS_PORT` | Port of the `docs` service on your machine. | `8123` | Yes |
