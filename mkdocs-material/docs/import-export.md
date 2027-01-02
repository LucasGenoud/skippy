# Import and export

These functions are in **Settings**, then **Backup & import**.

## Import from Google Keep

1. Open [Google Takeout](https://takeout.google.com) and export only Keep, as
   a zip file.
2. In Skippy, select **Import from Google Keep**.
3. Select the zip file.

Skippy adds the notes, their labels and their files. It does not change your
other notes. The maximum size of the zip file is 512 MB.

## Export your notes

Select **Export notes** to get a file that you can read in other apps. The
formats are Markdown, plain text and JSON. An export does not include attached
files or the trash.

## Make a personal backup

Select **Create backup** to get a zip file of all the workspaces that you own.
It includes the notes, labels, board columns, reminders, trash and attached
files. Use it to move your notes to another Skippy server.

!!! warning "A restore replaces your data"

    **Restore backup** replaces all the notes in the workspaces that you own.
    You cannot undo this. Make a new backup first.

This backup is for one account. The server also makes a
[nightly backup](backups.md) of all the accounts.
