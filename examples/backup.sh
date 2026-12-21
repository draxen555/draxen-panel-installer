#!/usr/bin/env bash
# Backup panel database + local config. Run from the installer folder.
# The output folder contains secrets. Encrypt it and never commit it.
set -euo pipefail
OUT="backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
echo "Dumping panel database (asks for MariaDB root password)..."
(cd panel && docker compose exec database sh -c "mysqldump -u root -p panel") > "$OUT/panel.sql"
cp panel/docker-compose.yml "$OUT/" 2>/dev/null || true
cp wings/config.yml "$OUT/" 2>/dev/null || true
chmod -R go-rwx "$OUT"
echo "Backup written to $OUT"
echo "Server worlds: use panel backups per server, or stop servers and copy wings/volumes."
