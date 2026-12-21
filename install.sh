#!/usr/bin/env bash
# Generic panel installer (your name, your domain)
# Interactive installer: stock Pterodactyl Panel + ABGameTheme + Wings,
# Cloudflare Tunnel, playit, and optional branding. No secrets are committed:
# every password is generated on your machine and stored in local files
# with mode 600. Read README.md before running this on a real server.
set -euo pipefail

say() { printf "\n== %s ==\n" "$*"; }
ask() { local var=$1 prompt=$2 def=${3:-}; local val; if [ -n "$def" ]; then read -r -p "$prompt [$def]: " val; val=${val:-$def}; else read -r -p "$prompt: " val; fi; printf -v "$var" "%s" "$val"; }
ask_yn() { local var=$1 prompt=$2 def=${3:-y}; local val; read -r -p "$prompt [y/n, default $def]: " val; val=${val:-$def}; case "$val" in y|Y|yes|YES) printf -v "$var" yes;; *) printf -v "$var" no;; esac; }


echo "Choose installer language / Pilih bahasa installer:"
echo "  1) English"
echo "  2) Bahasa Indonesia"
read -r -p "Language / Bahasa [1]: " LANG_CHOICE
case "${LANG_CHOICE:-1}" in 2|id|ID|indonesia) INSTALLER_LANG=id;; *) INSTALLER_LANG=en;; esac
if [ "$INSTALLER_LANG" = id ]; then
  T_WELCOME="Installer panel generik"
  T_PANEL_DOMAIN="Domain panel kamu"
  T_WINGS_DOMAIN="Domain Wings kamu"
  T_MC_DOMAIN="Domain Minecraft (opsional, untuk dokumentasi)"
  T_ADMIN_USER="Username admin"
  T_ADMIN_EMAIL="Email admin"
  T_APP_NAME="Nama panel yang ditampilkan"
  T_TUNNEL="Nama Cloudflare Tunnel"
else
  T_WELCOME="Generic panel installer"
  T_PANEL_DOMAIN="Your panel domain"
  T_WINGS_DOMAIN="Your Wings domain"
  T_MC_DOMAIN="Minecraft domain (optional, for documentation)"
  T_ADMIN_USER="Admin username"
  T_ADMIN_EMAIL="Admin email"
  T_APP_NAME="Panel display name"
  T_TUNNEL="Cloudflare Tunnel name"
fi
say "$T_WELCOME"
echo "This installs a stock Pterodactyl Panel (Docker Compose), the"
echo "open-source ABGameTheme, Wings, and optional Cloudflare Tunnel and"
echo "playit agents. Answer the questions first; nothing is installed"
echo "until you confirm the summary at the end of the questions."

ask PANEL_DOMAIN "$T_PANEL_DOMAIN" "panel.example.com"
ask WINGS_DOMAIN "$T_WINGS_DOMAIN" "wings.example.com"
ask MC_DOMAIN "$T_MC_DOMAIN" "mc.example.com"
ask ADMIN_USER "$T_ADMIN_USER" "admin"
ask ADMIN_EMAIL "$T_ADMIN_EMAIL" "admin@example.com"
ask APP_NAME "$T_APP_NAME" "My Panel"
ask TUNNEL_NAME "$T_TUNNEL" "mypanel"
ask TIMEZONE "Timezone" "Asia/Jakarta"
ask_yn INSTALL_THEME "Install ABGameTheme (GPL-3.0)?" y
ask_yn INSTALL_BRANDING "Apply optional branding (your logo, footer, title)?" n
ask_yn INSTALL_CLOUDFLARED "Install Cloudflare Tunnel (cloudflared)?" y
ask_yn INSTALL_PLAYIT "Install playit agent for Minecraft?" y
ask_yn INSTALL_WINGS "Download and prepare Wings?" y

say "Summary"
echo "Panel:  https://$PANEL_DOMAIN"
echo "Wings:  https://$WINGS_DOMAIN"
echo "MC doc: $MC_DOMAIN (Bedrock join uses the playit hostname, see README)"
echo "Admin:  $ADMIN_USER <$ADMIN_EMAIL>"
echo "Theme: $INSTALL_THEME  Branding: $INSTALL_BRANDING"
echo "Cloudflared: $INSTALL_CLOUDFLARED  playit: $INSTALL_PLAYIT  Wings: $INSTALL_WINGS"
ask_yn CONFIRM "Start installation now?" y
[ "$CONFIRM" = yes ] || { echo "Aborted. Nothing was changed."; exit 0; }

say "Checking tools"
command -v curl >/dev/null || { echo "curl is required. Install curl first."; exit 1; }
command -v openssl >/dev/null || { echo "openssl is required."; exit 1; }
if ! command -v docker >/dev/null; then
  echo "Docker was not found."
  ask_yn INSTALL_DOCKER "Install Docker with the official get.docker.com script?" y
  if [ "$INSTALL_DOCKER" = yes ]; then curl -fsSL https://get.docker.com | sudo sh; else echo "Install Docker, then run this script again."; exit 1; fi
fi
docker compose version >/dev/null 2>&1 || { echo "Docker Compose v2 is required (docker compose)."; exit 1; }
docker info >/dev/null 2>&1 || echo "Warning: docker info failed. You may need sudo or a new login session for the docker group."

ROOT=$(pwd)
mkdir -p panel wings/volumes wings/logs wings/tmp wings/archives branding
DB_PASS=$(openssl rand -hex 24)
DB_ROOT_PASS=$(openssl rand -hex 24)
REDIS_PASS=$(openssl rand -hex 24)
ADMIN_PASS=$(openssl rand -hex 12)

say "Writing docker-compose.yml (secrets stay local, mode 600)"
cat > panel/docker-compose.yml <<EOF
services:
  panel:
    image: ghcr.io/pterodactyl/panel:latest
    restart: unless-stopped
    ports:
      - "8080:80"
    environment:
      APP_URL: "https://$PANEL_DOMAIN"
      APP_NAME: "$APP_NAME"
      APP_LOCALE: "en"
      APP_ENVIRONMENT_ONLY: "false"
      TRUSTED_PROXIES: "*"
      RECAPTCHA_ENABLED: "false"
      DB_HOST: "database"
      DB_PORT: "3306"
      DB_DATABASE: "panel"
      DB_USERNAME: "pterodactyl"
      DB_PASSWORD: "$DB_PASS"
      CACHE_DRIVER: "redis"
      SESSION_DRIVER: "redis"
      QUEUE_CONNECTION: "redis"
      REDIS_HOST: "cache"
      REDIS_PASSWORD: "$REDIS_PASS"
      REDIS_PORT: "6379"
      TZ: "$TIMEZONE"
    volumes:
      - panel-var:/app/var
      - panel-logs:/app/storage/logs
    depends_on:
      - database
      - cache
  database:
    image: mariadb:11
    restart: unless-stopped
    command: --default-authentication-plugin=mysql_native_password
    environment:
      MYSQL_DATABASE: "panel"
      MYSQL_USER: "pterodactyl"
      MYSQL_PASSWORD: "$DB_PASS"
      MYSQL_ROOT_PASSWORD: "$DB_ROOT_PASS"
    volumes:
      - panel-db:/var/lib/mysql
  cache:
    image: redis:7-alpine
    restart: unless-stopped
    command: redis-server --requirepass "$REDIS_PASS"
volumes:
  panel-var:
  panel-logs:
  panel-db:
EOF
chmod 600 panel/docker-compose.yml

say "Starting panel, database, and cache"
(cd panel && docker compose up -d)
echo "Waiting for the panel container to answer on http://127.0.0.1:8080 ..."
for i in $(seq 1 60); do curl -fsS -o /dev/null http://127.0.0.1:8080/auth/login && break || sleep 5; done
curl -fsS -o /dev/null http://127.0.0.1:8080/auth/login || { echo "Panel did not come up. Check: cd panel && docker compose logs"; exit 1; }

say "Running database migrations"
(cd panel && docker compose exec -T panel php artisan migrate --seed --force)

say "Creating the admin user"
export ADMIN_USER ADMIN_EMAIL ADMIN_PASS APP_NAME
(cd panel && docker compose exec -T -e ADMIN_USER -e ADMIN_EMAIL -e ADMIN_PASS -e APP_NAME panel php artisan tinker --execute="DB::table(\x27users\x27)->updateOrInsert([\x27email\x27=>getenv(\x27ADMIN_EMAIL\x27)],[\x27uuid\x27=>Str::uuid(),\x27username\x27=>getenv(\x27ADMIN_USER\x27),\x27name_first\x27=>getenv(\x27APP_NAME\x27),\x27name_last\x27=>\x27admin\x27,\x27password\x27=>bcrypt(getenv(\x27ADMIN_PASS\x27)),\x27root_admin\x27=>1,\x27language\x27=>\x27en\x27,\x27created_at\x27=>now(),\x27updated_at\x27=>now()]);")
printf "Panel: https://%s\nUsername: %s\nEmail: %s\nPassword: %s\n" "$PANEL_DOMAIN" "$ADMIN_USER" "$ADMIN_EMAIL" "$ADMIN_PASS" > admin-credentials.txt
chmod 600 admin-credentials.txt
echo "Admin credentials were written to admin-credentials.txt (mode 600)."
echo "Open it, save the password in your password manager, then delete the file."

if [ "$INSTALL_THEME" = yes ]; then
  say "Downloading ABGameTheme (open source, GPL-3.0)"
  curl -fL -o abgame.pteroext https://github.com/AlexBZicker/ABGameTheme/releases/download/v1.0.0/abgame-1.0.0.pteroext || echo "Theme download failed. Download it manually from the ABGameTheme releases page."
  echo "Install the theme from the panel admin area (Extensions), then activate it."
  echo "Do not edit the theme JavaScript with sed. That breaks the login form."
fi

if [ "$INSTALL_BRANDING" = yes ]; then
  say "Applying optional branding"
  PANEL_CID=$(cd panel && docker compose ps -q panel)
  docker exec "$PANEL_CID" mkdir -p /app/public/branding /app/public/favicons
  docker cp branding/logo.png "$PANEL_CID:/app/public/branding/logo.png"
  docker cp branding/wordmark.png "$PANEL_CID:/app/public/branding/wordmark.png"
  docker cp branding/branding.js "$PANEL_CID:/app/public/branding/branding.js"
  echo "Branding files copied. Load /branding/branding.js from the wrapper"
  echo "Blade template as described in README.md, then run view:clear."
  echo "Note: recreating the panel container removes branding and theme files."
  echo "Re-run the branding and theme steps after every panel recreate."
fi

if [ "$INSTALL_WINGS" = yes ]; then
  say "Downloading Wings"
  ARCH=$(uname -m); case "$ARCH" in x86_64) WARCH=amd64;; aarch64|arm64) WARCH=arm64;; *) WARCH=amd64;; esac
  curl -fL -o wings/wings "https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_$WARCH"
  chmod +x wings/wings
  echo "Wings binary saved to wings/wings."
  echo "Next: create a Location and Node in the panel admin area, set the"
  echo "node FQDN to $WINGS_DOMAIN, HTTPS, behind proxy, daemon port 443,"
  echo "then paste the node configuration into wings/config.yml (mode 600)"
  echo "and add your panel origin to allowed_origins in that file, for example:"
  echo "  allowed_origins: [https://$PANEL_DOMAIN]"
  echo "Start Wings with: sudo ./wings/wings --config wings/config.yml"
fi

if [ "$INSTALL_CLOUDFLARED" = yes ]; then
  say "Downloading cloudflared"
  ARCH=$(uname -m); case "$ARCH" in x86_64) CARCH=amd64;; aarch64|arm64) CARCH=arm64;; *) CARCH=amd64;; esac
  curl -fL -o cloudflared "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$CARCH"
  chmod +x cloudflared
  echo "Run these steps yourself (they need your Cloudflare login):"
  echo "  ./cloudflared tunnel login"
  echo "  ./cloudflared tunnel create $TUNNEL_NAME"
  echo "  ./cloudflared tunnel route dns $TUNNEL_NAME $PANEL_DOMAIN"
  echo "  ./cloudflared tunnel route dns $TUNNEL_NAME $WINGS_DOMAIN"
  echo "Then write ~/.cloudflared/config.yml from examples/cloudflared-config.example.yml"
  echo "and run: ./cloudflared tunnel run $TUNNEL_NAME"
fi

if [ "$INSTALL_PLAYIT" = yes ]; then
  say "Downloading playit agent"
  curl -fL -o playit https://github.com/playit-cloud/playit-agent/releases/latest/download/playit-linux-amd64 || echo "playit download failed. Get the agent from playit.gg instead."
  chmod +x playit 2>/dev/null || true
  echo "Run ./playit once and claim the agent in your playit account."
  echo "Create a Minecraft Bedrock tunnel to 127.0.0.1:19132."
  echo "Bedrock 1.26 uses NetherNet: players must join with the playit"
  echo "hostname and port 19132. A custom domain CNAME does not work yet."
  echo "Set transport=nethernet and server-udp-ports=19132 in server.properties."
fi

say "Done"
echo "Panel (local):  http://127.0.0.1:8080"
echo "Panel (public): https://$PANEL_DOMAIN (after Cloudflare Tunnel is running)"
echo "Admin credentials: admin-credentials.txt (delete it after saving)"
echo "Read README.md for node setup, server creation, Bedrock, Java,"
echo "crossplay, backup, update, and troubleshooting."
