#!/usr/bin/env bash
# Restore panel database from a backup folder made by backup.sh.
# Usage: ./examples/restore.sh backups/YYYYMMDD-HHMMSS
set -euo pipefail
SRC="${1:?Usage: restore.sh backups/YYYYMMDD-HHMMSS}"
[ -f "$SRC/panel.sql" ] || { echo "No panel.sql in $SRC"; exit 1; }
echo "Restoring database from $SRC/panel.sql (asks for MariaDB root password)..."
(cd panel && docker compose exec -T database sh -c "mysql -u root -p panel") < "$SRC/panel.sql"
echo "Database restored. Restore wings/volumes and config files manually,"
echo "start Wings, cloudflared, and playit, then check every console."
