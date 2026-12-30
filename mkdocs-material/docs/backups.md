# Backups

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
the `server` service, then run `docker compose up -d`:

```yaml
    volumes:
      - app_data:/data
      - ./backups:/backups
```

## Restore a backup

1. Stop Skippy:

    ```sh
    docker compose stop server
    ```

2. List the backups:

    ```sh
    docker compose run --rm server /app/sticky-notes-server restore
    ```

3. Restore one by its name, or `latest` for the newest:

    ```sh
    docker compose run --rm server /app/sticky-notes-server restore latest
    ```

4. Start Skippy again with `docker compose up -d`.

The database it replaces is kept beside the restored one in the `app_data`
volume, named `sticky_notes.db.before-restore-...`. Everything goes back to
how it was that night, passwords and sign-ins included.

To move to a new machine, copy the `backups` folder and the Compose file
there, with `.env` if you have one, then follow steps 3 and 4.

With a Compose file that is not named `docker-compose.yml`, add `-f <file>` after
`docker compose` in every command.

The settings are in [Configuration](configuration.md#backup-settings).
