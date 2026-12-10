#!/bin/sh
set -eu

# Named volumes created by older images contain root-owned databases/uploads.
# Repair their ownership before dropping privileges so upgrades remain safe.
if [ "$(id -u)" = "0" ]; then
    chown -R sticky-notes:sticky-notes /data
    # The backup folder may be a network drive that refuses ownership changes.
    if [ -d /backups ]; then
        chown -R sticky-notes:sticky-notes /backups \
            || echo "could not take ownership of /backups; backups may fail" >&2
    fi
    exec gosu sticky-notes "$@"
fi

exec "$@"
