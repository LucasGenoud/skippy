# Voice, search and AI

Each of these runs on a service you choose. All are optional, and Skippy
works without them.

| In Settings, AI & search | What it does | Works with |
| --- | --- | --- |
| **AI provider** | Labeling, notes chat, AI writing | Any OpenAI-compatible API, such as OpenAI or Ollama |
| **Semantic search** | Search by meaning, and notes chat | Any OpenAI-compatible embeddings API; Ollama with `bge-m3` works |
| **Voice transcription** | Transcribes voice notes | Any OpenAI-compatible transcription API, or a [Whisper web service](https://github.com/ahmetoner/whisper-asr-webservice) |
| **Text recognition (OCR)** | Finds pictures by the text in them | A [Tesseract server](https://github.com/hertzg/tesseract-server) |

Each row shows whether the feature is set up.

## Set one up

1. Open **Settings**, then **AI & search**, and select the feature.
2. Select **Server and model** for the AI provider, or the row ending in
   **service** for the others. Text recognition opens it directly.
3. Enter the address, with the key and model if it needs them.
4. Select **Test connection**, then **Save**.

The service then runs in every workspace you own, for everyone in it. Members
never see the address or the key. Notes and pictures you already have are
processed in the background; for an older recording, open its note and choose
**Transcribe again**.

If the server already provides a service, the row says **Provided by the
server** and there is nothing to do. Entering your own uses it instead, in your
workspaces only.

## Turn one off in a workspace

Open the workspace's settings, listed under **Workspaces** in **Settings**,
then **AI and services**. The switches apply to everyone in the workspace, and
only its owner can change them.

## Voice notes

Each new recording is transcribed on its own. The note shows "Transcribing"
until the text arrives.

- To stop this for your own recordings, open **Settings**, **AI & search**,
  **Voice transcription**, and turn off **Automatic transcription**. Each
  person chooses for themselves.
- To transcribe a recording again, open the note, open its menu, and choose
  **Transcribe again**. This replaces the transcript.
- If a transcription fails, the note shows **Retry**.

## What chat reads

The line above the message field says which notes the next answer draws on.
Select it to switch between the open collection, the open workspace, and all
workspaces. Each answer also names the place it searched.

With **All workspaces**, chat runs on the AI provider of your own default
workspace, so notes from workspaces shared with you are sent there. It skips
any workspace whose owner turned off chat.

## Services on your private network

Skippy refuses private addresses that a user enters, so nobody can use it to
reach machines behind your firewall. To allow yours, list them on the
`server` service:

```yaml
    environment:
      TRUSTED_SERVICE_HOSTS: ollama:11434, 192.168.1.20
```

An entry with a port allows that port only. Everyone with an account on the
server can then use those addresses.

## Set them up for everyone

Whoever runs the server can provide the services to all accounts with
environment variables instead: `EMBED_*`, `TRANSCRIBE_*` or `WHISPER_URL`, and
`OCR_*` give every account a default that it can replace, and `LLM_*` sets the
AI provider for good. See [Configuration](configuration.md#ai-provider).
