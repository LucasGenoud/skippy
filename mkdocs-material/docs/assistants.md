# Connect an AI assistant

An assistant such as Claude can search and read your notes. If you permit it,
the assistant can also create and change notes. Skippy uses the Model Context
Protocol (MCP) for this.

## Create a token

1. Open **Settings**, **AI & search**, **Assistant access (MCP)**.
2. Select **New token** and enter a name.
3. Select the permissions and the workspaces.
4. Copy the token. Skippy shows it only one time.

| Permission | What the assistant can do |
| --- | --- |
| **Read only** | Search, list and read notes |
| **Read and write** | Also create notes, add text to them, and edit them |
| **Full control** | Also archive, move, delete and restore notes |

An assistant cannot share notes or empty the trash. A note that it deletes goes
to the trash.

## Connect the assistant

=== "Claude Code"

    Skippy shows this command when you create the token. Run it in a terminal:

    ```sh
    claude mcp add --transport http skippy https://notes.example.com/api/mcp --header "Authorization: Bearer skp_..."
    ```

=== "Other assistants"

    Add an MCP server with these values:

    | Setting | Value |
    | --- | --- |
    | Transport | Streamable HTTP |
    | URL | `https://notes.example.com/api/mcp` |
    | Header | `Authorization: Bearer <token>` |

## Limit the access

When you create a token, you can select the workspaces that it can use. If you
select all workspaces, this includes the workspaces that you join later.

The owner of a workspace can also block all assistants. To do this, turn off
**Assistant access (MCP)** in **AI and services** in the workspace settings.

## Change or revoke a token

The page that creates tokens also shows all of them.

- To change the permissions or the workspaces, select **Change access**. On a
  phone, tap the token. The assistant keeps the same token.
- To stop the access immediately, revoke the token.

Skippy revokes all your tokens when you reset your password. If a token is
limited to some workspaces, Skippy revokes it when the last one is deleted.
