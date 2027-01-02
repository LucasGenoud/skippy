# Backups

Skippy makes a backup each night at 03:00 UTC. The backup includes all
the accounts, notes, settings and attached files.

## Find your backups

The backups are in the `backups` folder, next to your Compose file:

| Item | Contents |
| --- | --- |
| `skippy-<date>-<time>Z.db` | The notes, accounts and settings of one night |
| `attachments` | The attached files of all the backups |

Skippy keeps one backup for each of the last 7 days and the last 4 weeks. If
Skippy was off at 03:00, it makes the backup when it starts.

!!! warning "Copy the backups to another machine"

    If the disk fails, you lose Skippy and its backups together. Copy the full
    `backups` folder to another machine or to cloud storage. Keep the copy
    private. It is not encrypted, and it contains your notes and API keys.

If you have no `backups` folder, add the last line of this example to the
`server` service. Then run `docker compose up -d`.

```yaml
    volumes:
      - app_data:/data
      - ./backups:/backups
```

## Restore a backup

!!! warning "All the data goes back to the date of the backup"

    Changes after that date are not in the restored data. Passwords and
    sign-ins also go back.

1. Stop Skippy:

    ```sh
    docker compose stop server
    ```

2. Show the list of backups:

    ```sh
    docker compose run --rm server /app/sticky-notes-server restore
    ```

3. Restore the newest backup. For a different one, replace `latest` with its
   name:

    ```sh
    docker compose run --rm server /app/sticky-notes-server restore latest
    ```

4. Start Skippy:

    ```sh
    docker compose up -d
    ```

Skippy keeps the replaced database in the `app_data` volume. Its name starts
with `sticky_notes.db.before-restore-`.

## Move to another machine

1. Stop Skippy on the old machine.
2. Copy the Compose file, the `backups` folder, and the `.env` file if you have
   one.
3. On the new machine, do steps 3 and 4 of [Restore a backup](#restore-a-backup).

The newest backup is from last night. To include the changes of today, first
make a new backup. Set [`BACKUP_TIME`](configuration.md#backup-settings) to a
time in the next few minutes, in UTC, and wait for the new file.

## Change the schedule

To change the time or the number of backups, read
[Configuration](configuration.md#backup-settings).
