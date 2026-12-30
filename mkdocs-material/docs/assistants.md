# Connect an AI assistant

Skippy includes a Model Context Protocol (MCP) server, so an assistant such
as Claude can search and read your notes and, if you allow it, change them.
It signs in with a token you create.

## Create a token

1. In Skippy, open **Settings**, **AI & search**, **Assistant access (MCP)**,
   and choose **New token**.
2. Name the token, then choose what it may do and which workspaces it
   reaches.
3. Copy the token. It is shown once.

## Connect the assistant

For Claude Code, the dialog shows a ready command:

```sh
claude mcp add --transport http skippy https://notes.example.com/api/mcp --header "Authorization: Bearer skp_..."
```

Any other MCP client connects to `https://<your server>/api/mcp` over
Streamable HTTP with the header `Authorization: Bearer <token>`.

## What a token allows

| Level | What the assistant may do |
| --- | --- |
| **Read only** | Search, list, and read notes |
| **Read and write** | Also create notes, add to them, and edit them |
| **Full control** | Also archive, move, delete, and restore notes |

Deleting moves a note to the trash, as in the app. No level shares notes or
empties the trash. Trashing, restoring, and moving a note to another
workspace stay with the workspace's owner, as they do in the app.

A token reaches every workspace you belong to, including ones you join later,
or only those you tick under **Workspaces**, so an assistant for work never
sees your personal notes. Either way it skips a workspace whose owner turned
off **Assistant access (MCP)** in its settings.

## Change or revoke a token

The same page lists your tokens, and revokes them. **Change access** changes a
token's level or workspaces (on a phone, tap the token); the assistant keeps
the same token.

Resetting your password revokes every token. A token limited to some
workspaces is revoked once the last of them is deleted.
