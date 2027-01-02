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

If there is a problem after an update, restore a [backup](backups.md).

## Common commands

| Task | Command |
| --- | --- |
| Start Skippy, or apply a change | `docker compose up -d` |
| Stop Skippy | `docker compose down` |
| See the status | `docker compose ps` |
| Read the logs | `docker compose logs -f server` |

!!! warning "Do not add `-v` to `docker compose down`"

    The `-v` option deletes the volumes. Your notes and files are in a volume.
