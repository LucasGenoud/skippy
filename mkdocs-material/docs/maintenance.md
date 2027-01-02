# Update and maintain

Do these commands in the folder that contains your Compose file.

## Update Skippy

1. Get the new version:

    ```sh
    docker compose pull
    ```

2. Start it:

    ```sh
    docker compose up -d
    ```

Your notes, accounts and files do not change. Skippy makes a
[backup](backups.md) each night, and you can restore it if there is a problem.

## Common commands

| Task | Command |
| --- | --- |
| Start Skippy, or apply a change | `docker compose up -d` |
| Stop Skippy | `docker compose down` |
| See the status | `docker compose ps` |
| Read the logs | `docker compose logs -f server` |

!!! warning "Do not add `-v` to `docker compose down`"

    The `-v` option deletes the volumes. Your notes and files are in a volume.

## Solve problems

| Problem | What to do |
| --- | --- |
| The page does not open | Read the logs. Make sure that no other program uses port 8787. |
| The page opens on the server but not on other devices | Make sure that the firewall permits port 8787. Use the address of the server, not `localhost`. |
| The app cannot sign in through the domain name | Make sure that `PUBLIC_URL` is the same as the address in the browser. |
| Changes do not show live | Make sure that the [proxy](domain.md#set-up-the-proxy) permits WebSocket connections. |
| The browser does not record voice notes | Use HTTPS. Browsers block the microphone on HTTP pages. |
| There is no password reset | Set up [email](configuration.md#email) and `PUBLIC_URL`. |
| A service on your network is refused | Add it to [`TRUSTED_SERVICE_HOSTS`](services.md#use-a-service-on-your-network). |
| Skippy waits for a long time at the first start | Whisper downloads its model first. Read its logs with `docker compose logs -f whisper`. |

If the problem continues,
[open an issue](https://github.com/LucasGenoud/skippy/issues).
