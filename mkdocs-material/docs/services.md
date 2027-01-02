# Set up AI services

AI is optional. Connect only the services that you want, from a provider or on
your own machine.

| Service | What you get | What you can connect |
| --- | --- | --- |
| **AI provider** | Chat, automatic labels, and help to write | An OpenAI-compatible API, such as OpenAI or Ollama |
| **Semantic search** | Finds notes by idea, not only by exact words. Chat also needs it. | An OpenAI-compatible embeddings API, such as Ollama with `bge-m3` |
| **Voice transcription** | Text from voice notes | An OpenAI-compatible transcription API, or [Whisper](whisper.md) |
| **Text recognition (OCR)** | Search in the text of pictures | [Tesseract](whisper.md) |

To run transcription and text recognition next to Skippy, use the
[Whisper and Tesseract](whisper.md) file. It connects them for you.

## Connect a service

1. Open **Settings**, then **AI & search**.
2. Select the service.
3. Select **Server and model**, or the row that ends with **service**. Text
   recognition does not have this step.
4. Enter the address. If the service needs a key or a model, enter them too.
5. Select **Test connection**.
6. Select **Save**.

The service works in all the workspaces that you own, for all their members.
Members cannot see the address or the key.

Skippy then processes your notes and pictures in the background. For an old
recording, open the note and select **Transcribe again**.

If a row shows **Provided by the server**, the service is ready. You can enter
your own service to replace it in your workspaces.

## Chat with your notes

Chat answers questions from your notes and shows which notes it used. It can
also create a note or add text to one.

The line above the message box shows which notes chat reads. Select it to
change to the open collection, the open workspace or all workspaces.

!!! note "Notes from other owners"

    With **All workspaces**, chat uses the AI provider of your default
    workspace. Thus, this provider receives notes from workspaces that other
    people share with you. Chat does not read a workspace if its owner turned
    chat off.

## Voice notes

Skippy transcribes each new recording. If this fails, select **Retry** in the
note.

To stop this for your own recordings, turn off **Automatic transcription** in
**Settings**, **AI & search**, **Voice transcription**.

## Turn off AI in a workspace

1. Open **Settings** and select the workspace under **Workspaces**.
2. Select **AI and services**.
3. Turn off the features that you do not want.

Only the owner can change these settings. They apply to all the members.

## Use a service on your network

Skippy blocks private addresses that users enter. This protects the other
machines on your network. To permit an address, add it to the `server` service
in `docker-compose.yml`:

```yaml
services:
  server:
    environment:
      TRUSTED_SERVICE_HOSTS: ollama:11434, 192.168.1.20
```

If an entry has a port, Skippy permits only that port. All the accounts on the
server can use these addresses.

## Set up services for all accounts

You can also set the services on the server, with environment variables. Then
users have nothing to set up.

```yaml
services:
  server:
    environment:
      LLM_BASE_URL: https://api.openai.com/v1
      LLM_API_KEY: sk-...
      LLM_MODEL: gpt-5-mini
      EMBED_URL: http://ollama:11434/v1
      EMBED_MODEL: bge-m3
```

Users can replace the search, transcription and text recognition services.
They cannot replace an AI provider that the server sets. For all the variables,
read [Configuration](configuration.md#ai-provider).
