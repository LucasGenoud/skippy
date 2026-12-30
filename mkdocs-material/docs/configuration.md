# Configuration

Skippy needs none of these to run. They are environment variables on the
`server` service, for what cannot be set in the app or to set something for
every account at once.

| Category | Variables | Sets up |
| --- | --- | --- |
| [Address and sign-in](#address-and-sign-in) | `PUBLIC_URL`, `PASSWORD_LOGIN`, `OIDC_*` | Public address, password sign-in, single sign-on |
| [AI provider](#ai-provider) | `LLM_*` | Labeling, notes chat, AI writing |
| [Semantic search](#semantic-search) | `EMBED_*` | Search by meaning |
| [Voice notes](#voice-notes-transcription) | `WHISPER_URL`, `TRANSCRIBE_*` | Transcription |
| [Image text](#image-text-tesseract) | `OCR_URL`, `OCR_LANGUAGES` | Searchable text in pictures |
| [Email](#email) | `SMTP_*` | Email reminders, password reset emails |
| [Attachment storage](#attachment-storage) | `STORAGE`, `UPLOADS`, `S3_*`, `GARAGE_*` | Where files are kept |
| [Backups](#backup-settings) | `BACKUP_*` | Nightly backups |
| [Private network](#private-network) | `TRUSTED_SERVICE_HOSTS`, `ALLOW_PRIVATE_USER_ENDPOINTS`, `UNFURL_ALLOW_PRIVATE`, `TELEGRAM_API` | What Skippy may connect to |
| [Server](#server) | `ADDR`, `DB`, `WEB` | Paths and listen address |
| [Documentation site](#documentation-site-port) | `DOCS_PORT` | Port of the local docs |

## How to set them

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

**With a Compose file copied from these docs**, add the variables under
`environment:` on the `server` service. The short files do not read `.env`.

```yaml
services:
  server:
    environment:
      PUBLIC_URL: https://notes.example.com
```

After a change, run `docker compose up -d` again. A switch takes `true` or
`false`.

## Address and sign-in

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
[Single sign-on](sso.md).

## AI provider

Runs automatic labeling, notes chat, and AI writing. Without these
variables, each user sets up their own provider in Settings, AI & search.
Each one you set applies to every user, who can no longer change it and
never sees the key.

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

## Semantic search

Lets people search notes by meaning, not only by words. These set the
server's default: an account that enters its own
[embedding service](services.md) uses that one in the workspaces it owns.
None of the setups includes one; Ollama with `bge-m3` works.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `EMBED_URL` | Address of an OpenAI-compatible embeddings API, including its version, such as `http://ollama:11434/v1`. Turns semantic search on. | Unset | Yes |
| `EMBED_MODEL` | Embedding model. Changing it re-indexes, on the next start, every note that uses the server's service. | `bge-m3` | Yes |
| `EMBED_API_KEY` | Key for that API, if it needs one. | Unset | Yes |

## Voice notes (transcription)

These set the server's default, which an account can replace with its own
[transcription service](services.md) in the workspaces it owns. Skippy talks to one
of two kinds:

- **Whisper** through `WHISPER_URL`, the Whisper web service in the simple and
  all Compose files. It runs on a CPU or a GPU.
- **Any OpenAI-compatible transcription API** through `TRANSCRIBE_URL`, such
  as Cohere Transcribe served by vLLM, or a hosted service.

When both are set, `TRANSCRIBE_URL` is used.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `WHISPER_URL` | Address of the Whisper service. Turns transcription on. Skippy keeps trying if Whisper is not ready at startup. | Unset; the simple and all files use `http://whisper:9000` | No |
| `TRANSCRIBE_URL` | Address of an OpenAI-compatible transcription API, including its version, such as `http://transcribe:8000/v1`. Turns transcription on and replaces Whisper. | Unset | Yes |
| `TRANSCRIBE_MODEL` | Model name to request. Required with `TRANSCRIBE_URL`. | Unset | Yes |
| `TRANSCRIBE_API_KEY` | Key for that API, if it needs one. | Unset | Yes |
| `TRANSCRIBE_IDLE_SLEEP` | Seconds without a recording before Skippy puts a vLLM server to sleep, freeing its GPU memory. The next recording wakes it. Needs vLLM's sleep mode; see [Cohere Transcribe on a GPU](cohere.md). | Unset: the model stays loaded | Yes |

To pick a Whisper model or use a GPU, see
[Whisper and Tesseract](whisper.md#choose-a-speech-model). To use Cohere
Transcribe instead, see [Cohere Transcribe on a GPU](cohere.md).

## Image text (Tesseract)

These set the server's default, which an account can replace with its own
[OCR service](services.md) in the workspaces it owns.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `OCR_URL` | Address of the Tesseract service. Turns image text on. | Unset; the simple and all files use `http://tesseract:8884` | No |
| `OCR_LANGUAGES` | Languages to read, joined with `+`, such as `fra+eng`. | `eng` | Yes |

## Email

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

## Attachment storage

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `STORAGE` | Where attachments go: `disk` or `s3`. | `disk`; the all file uses `s3` | No |
| `UPLOADS` | Attachment folder when `STORAGE` is `disk`. | `/data/uploads` | No |
| `S3_URL` | S3 endpoint. Required with `s3`. | The all file uses `http://garage:3900` | No |
| `S3_ACCESS_KEY` | S3 access key. Required with `s3`. | Unset | Yes |
| `S3_SECRET_KEY` | S3 secret key. Required with `s3`. | Unset | Yes |
| `S3_REGION` | S3 region. | `garage` | No |
| `S3_BUCKET_PREFIX` | Attachments go in the bucket `<prefix>attachments`. | `sticky-notes-` | No |

With `s3`, Skippy does not start if `S3_URL`, `S3_ACCESS_KEY` or
`S3_SECRET_KEY` is missing.

With [Garage](storage.md), these are set on the `garage` service. Its setup
writes the first three.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `GARAGE_RPC_SECRET` | Secret Garage uses internally. | Unset | Yes |
| `GARAGE_DEFAULT_ACCESS_KEY` | Access key Garage creates. Must equal `S3_ACCESS_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_SECRET_KEY` | Secret key Garage creates. Must equal `S3_SECRET_KEY`. | Unset | Yes |
| `GARAGE_DEFAULT_BUCKET` | Bucket Garage creates. Must be `<S3_BUCKET_PREFIX>attachments`. | `sticky-notes-attachments` | No |

## Backup settings

See [Backups](backups.md).

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `BACKUP_TIME` | When to back up each day, such as `03:00`, or `off`. On the server's clock, which is UTC in Docker. | `03:00` | Yes |
| `BACKUP_KEEP_DAILY` | How many daily backups to keep. | `7` | Yes |
| `BACKUP_KEEP_WEEKLY` | How many weekly backups to keep. | `4` | Yes |
| `BACKUP_DIR` | Backup folder. It must already exist. Outside Docker there is none until you set it, and backups are off. | `/backups` | No |

## Private network

By default, Skippy refuses to connect to addresses on your private network
for an address a user entered or a link in a note, so nobody can use it to
reach machines behind your firewall. Addresses you set yourself, in the
variables on this page, are always allowed.

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `TRUSTED_SERVICE_HOSTS` | Private hosts that users may enter for their own services, AI provider, ntfy, or mail server, separated by commas, such as `ollama:11434, 192.168.1.20`. Without a port, every port of the host is allowed. | Unset | Yes |
| `ALLOW_PRIVATE_USER_ENDPOINTS` | `true` lets users enter any host on your private network. Prefer the list above. | Off | Yes |
| `UNFURL_ALLOW_PRIVATE` | `true` allows link previews of hosts on your private network. | Off | No |
| `TELEGRAM_API` | Telegram Bot API address, for a self-hosted Bot API server. | `https://api.telegram.org` | No |

## Server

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

## Documentation site port

| Variable | What it sets | Default | `.env` |
| --- | --- | --- | --- |
| `DOCS_PORT` | Port of the `docs` service on your machine. | `8123` | Yes |
