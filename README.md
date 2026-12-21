# Panel Installer

**Language / Bahasa:** [English](README.md) | [Bahasa Indonesia](README.id.md)

A practical installer and field guide for running a Minecraft panel that
uses your own name and domain, without forking the panel itself.

It installs:

- Stock Pterodactyl Panel 2.x with Docker Compose (panel, MariaDB, Redis)
- ABGameTheme, an open-source theme (GPL-3.0), tested on Panel 2.0.0
- Wings, the Pterodactyl daemon that actually runs game servers
- Cloudflare Tunnel, so the panel and Wings get public HTTPS hostnames
  without opening inbound ports on your machine
- playit, so Minecraft players can join from the internet
- Optional branding: your logo, wordmark, favicon, title, footer text

![Dashboard](docs/screenshots/dashboard.png)

![MMA console](docs/screenshots/console-mma.png)

![Codespace terminal](docs/screenshots/codespace.png)

## Read this first

This project was built and tested inside GitHub Codespaces (4 cores, 16 GB
RAM, 32 GB disk). It also works on a normal Linux VPS. The differences
matter:

- A Codespace stops when it is idle and has a maximum session length.
  When it stops, the panel, Wings, Minecraft, playit, and cloudflared
  all stop with it. Players cannot join a stopped Codespace.
- Free Codespaces quota is limited, and a 4-core machine burns core-hours
  faster than a 2-core machine.
- Processes you start by hand (Wings, playit, cloudflared) do not restart
  by themselves after a Codespace restart. Start them again, or write a
  small start script and run it every time.
- For a server that must stay online 24/7, use a VPS or a home machine
  that stays on. The installer steps are the same.

## Prerequisites

You need:

1. A Linux machine or Codespace with Docker and Docker Compose v2.
   The installer can install Docker for you with the official script.
2. At least 4 GB RAM for panel + Wings + one Bedrock server. 8 GB or
   more is comfortable. Java servers want more RAM than Bedrock.
3. A domain on Cloudflare, if you want public panel and Wings hostnames
   such as panel.example.com and wings.example.com.
4. A free playit.gg account, if players join from outside your network.
5. Basic terminal skills: cd, ls, editing a text file, reading logs.

You do not need to open inbound ports if you use Cloudflare Tunnel for
the panel and Wings, and playit for Minecraft. That is the whole point
of this setup: it works behind NAT, in Codespaces, and on home internet.

## Quick start

Clone this repository, then run the installer:

    git clone https://github.com/draxen555/draxen-panel-installer.git
    cd draxen-panel-installer
    chmod +x install.sh
    ./install.sh

The installer asks questions first and installs nothing until you
confirm the summary:

- Panel domain, Wings domain, Minecraft domain (documentation only)
- Admin username, admin email, panel display name, timezone
- Whether to install ABGameTheme, draxen branding, Cloudflare Tunnel,
  playit, and Wings

Then it generates random database, Redis, and admin passwords on your
machine, writes panel/docker-compose.yml with mode 600, starts the
containers, runs migrations, creates the admin user, and writes the
admin login to admin-credentials.txt (mode 600). Open that file, save
the password in your password manager, and delete the file.

No password, token, or secret is ever committed to this repository.
If you fork this project, keep it that way. See Security below.

## Cloudflare Tunnel and DNS

The panel listens on local port 8080 and Wings on local port 8081.
Cloudflare Tunnel publishes both over HTTPS without inbound ports.

1. Log in and create a named tunnel:

       ./cloudflared tunnel login
       ./cloudflared tunnel create mypanel

2. Route your two hostnames to the tunnel. This creates the DNS records
   for you, proxied through Cloudflare:

       ./cloudflared tunnel route dns mypanel panel.example.com
       ./cloudflared tunnel route dns mypanel wings.example.com

3. Write ~/.cloudflared/config.yml. A template is in
   examples/cloudflared-config.example.yml. The shape is:

       tunnel: <your-tunnel-id>
       credentials-file: /home/you/.cloudflared/<your-tunnel-id>.json
       ingress:
         - hostname: panel.example.com
           service: http://127.0.0.1:8080
         - hostname: wings.example.com
           service: http://127.0.0.1:8081
         - service: http_status:404

4. Validate and run it:

       ./cloudflared tunnel ingress validate
       ./cloudflared tunnel run mypanel

5. Check both hostnames:

       curl -I https://panel.example.com/auth/login   # expect 200
       curl -I https://wings.example.com/api/system   # expect 401

   A 401 from Wings is correct. It means Wings is reachable and is
   refusing an unauthenticated request, exactly as it should.

Keep the tunnel credentials file private. It is a secret. Never commit
it, never paste it into chat, and keep it out of screenshots.

Do not point the panel or Wings hostname at a quick tunnel
(trycloudflare), a forwarded Codespaces port, or a random TCP proxy.
Those break cookies, websockets, or both. A named Cloudflare Tunnel is
the boring, working answer.

## Node and Wings setup

The panel alone cannot run servers. Wings does that. After the panel
is up:

1. Log in to the panel as admin.
2. Open the admin area and create a Location, for example short code
   mypanel.
3. Create a Node in that location:
   - FQDN: wings.example.com
   - Communicate over SSL: yes
   - Behind proxy: yes
   - Daemon port: 443 (Cloudflare Tunnel terminates TLS and forwards
     to local Wings on 8081)
   - SFTP port: 2022
   - Memory and disk: set real limits for your machine, not fantasy
     numbers. Overcommitting RAM is how panels die at 3 a.m.
4. Open the node Configuration tab and copy the generated config into
   wings/config.yml. Set the file mode to 600. It contains the node
   token. Treat it like a password.
5. In wings/config.yml, make sure these values match your setup:
   - api.port: 8081
   - remote: http://127.0.0.1:8080 (Wings talks to the panel locally)
   - allowed_origins contains your panel origin, for example
     allowed_origins: [https://panel.example.com]

   The allowed_origins line is not optional. Without it the browser
   console websocket is rejected and every server looks Offline even
   though it is running. This is the single most common Wings console
   problem in this setup.

6. Start Wings:

       sudo ./wings/wings --config wings/config.yml

7. Create an allocation on the node, for example 0.0.0.0 port 19132 for
   Bedrock, or 25565 for Java. The allocation is the port inside your
   machine. The public join port comes from playit, see below.

## Creating a Minecraft server

In the panel admin area, create a server for your user, pick the node,
pick an allocation, and pick an egg:

- Bedrock: the Minecraft Bedrock egg. It downloads the latest Bedrock
  Dedicated Server from Mojang during install.
- Java: a Paper or Purpur egg for plugins, or vanilla for plain Java.

Give Bedrock at least 1-2 GB RAM and Java at least 2-4 GB. Set CPU and
disk limits you can actually afford. Start the server once, watch the
console until it says the server started, then type list in the console.
You should get a player count back, for example 0/20. If the console
input is disabled and the status says Offline, the websocket is broken.
Check allowed_origins in wings/config.yml first.

## Bedrock and playit (read this, it changed)

Bedrock Dedicated Server 1.26 no longer uses the old RakNet UDP-only
transport. It uses NetherNet, which needs TCP and UDP on the same port
plus a signaling service. Two consequences surprise everyone:

1. In server.properties you need:

       server-port=19132
       server-udp-ports=19132
       transport=nethernet

2. A custom domain CNAME to a playit hostname does not work for
   NetherNet yet. Players must join with the playit hostname itself,
   for example your-tunnel.tun.ply.gg, port 19132. Joining through
   mc.example.com fails with a Terracotta error even when DNS is fine.

playit setup:

1. Run ./playit once and claim the agent in your playit account.
2. Create a Minecraft Bedrock tunnel pointing at 127.0.0.1:19132.
3. Confirm the tunnel shows ONLINE and type NetherNet with signaling.
4. Give players the playit hostname and port 19132.

A tested Bedrock server.properties is in examples/server.properties.bedrock.
Highlights from the reference server (survival, normal difficulty):

- online-mode=false allows players without Xbox sign-in. Understand the
  trade-off: identity is not verified, so names can be spoofed. Use an
  allow-list or keep online-mode=true if that matters to you.
- keepinventory, command blocks off, one-player sleep, and PvP off are
  set with gamerules and pvp=false. Commands are in the example file.
- view-distance=16 and tick-distance=4 keep mob and chunk load sane on
  a small machine. Vanilla Bedrock has no Paper-style mob caps.
- Only clients whose protocol matches the server version can join.
  Vanilla Bedrock has no ViaVersion. A much older client is rejected.

## Java servers

Java is simpler than Bedrock here. A Paper server listens on TCP 25565.
Create a playit Minecraft Java tunnel to 127.0.0.1:25565 and give
players the playit hostname. A custom domain can work for Java with an
SRV record, because Java clients read SRV records. Bedrock clients do
not, which is why the Bedrock custom-domain trick fails.

## Crossplay: Java and Bedrock together

Crossplay means one Java server that Bedrock players can also join.
The usual stack is:

- Paper (Java server software with a plugin API)
- Geyser, a plugin that translates Bedrock protocol to Java protocol
- Floodgate, a plugin that lets Bedrock players join without a Java
  account, using their Xbox identity instead

Steps:

1. Create a Paper server in the panel with two allocations: 25565 for
   Java and 19132 for Bedrock (Geyser).
2. Download Geyser and Floodgate from their official sites and put the
   jars in the server plugins folder. Use the Paper/Spigot builds.
3. Start the server once so the plugins write their config files.
4. In the Geyser config, set the Bedrock port to 19132 and the auth
   type to floodgate. In the Floodgate config, keep the generated key
   file private and use the same key anywhere Floodgate asks for it.
5. Create two playit tunnels: Minecraft Java to 25565 and Minecraft
   Bedrock to 19132. Give Java players the Java hostname and Bedrock
   players the Bedrock hostname.
6. Test with one Java client and one Bedrock client before inviting
   everyone. Check skins, inventory, and movement, not just login.

Honest limits: crossplay is translation, not magic. Some Java mechanics,
redstone timing, and combat feel different for Bedrock players, and
plugin menus built for Java can look broken on Bedrock. If your group
is Bedrock-only, a native Bedrock server is simpler and faster.

## Ports at a glance

| Service | Local port | Public path |
| --- | --- | --- |
| Panel | 8080 TCP | Cloudflare Tunnel HTTPS |
| Wings API and console websocket | 8081 TCP | Cloudflare Tunnel HTTPS |
| Wings SFTP | 2022 TCP | Local or your own tunnel, optional |
| Bedrock NetherNet | 19132 TCP + UDP | playit Bedrock tunnel |
| Java | 25565 TCP | playit Java tunnel |
| MariaDB and Redis | container only | Never publish these |

## Theme and optional branding

ABGameTheme is a real open-source theme, not a CSS paste job. Install
the .pteroext file from the panel admin Extensions area and activate
it. Keep its license and attribution in the source. The same goes for
Pterodactyl itself: rebranding the visible UI is fine, deleting license
files is not.

Optional branding is deliberately boring: a small script in
branding/branding.js replaces visible text, title, logo, and footer,
plus logo and wordmark images in branding/. Load it from the wrapper
Blade template before the closing body tag, then clear the view cache:

    docker compose exec panel php artisan view:clear

Two warnings from real experience:

1. Never run sed over the panel or theme JavaScript bundles to replace
   brand text. It corrupts identifiers and the login form silently
   stops working with no error message. Branding belongs in a display
   script and in APP_NAME, not in minified bundles.
2. Recreating the panel container removes theme files, branding files,
   favicons, and template edits, because they live in the container
   filesystem. After docker compose up --force-recreate, reinstall the
   theme and branding, then clear caches. Your database, users, nodes,
   and servers survive, because they live in volumes and MariaDB.

## Backup and restore

Back up three things, and test the restore before you need it:

1. Panel database:

       cd panel && docker compose exec database sh -c "mysqldump -u root -p panel" > panel-backup.sql

   The command asks for the MariaDB root password from your local
   docker-compose.yml. Store the dump somewhere private.
2. Server files and worlds: use panel backups per server, or copy the
   Wings volumes directory while servers are stopped.
3. Local config: panel/docker-compose.yml, wings/config.yml, and your
   cloudflared config. These contain secrets. Encrypt the backup.

Restore is the reverse: start a fresh panel with the same compose file,
import the SQL dump, restore Wings volumes, restore config files with
mode 600, start Wings, cloudflared, and playit, then check the console
websocket and run list on every server.

Never commit backups, worlds, dumps, or config files to git. The
.gitignore in this repository already blocks the usual accidents.

## Updating

- Panel: cd panel && docker compose pull && docker compose up -d,
  then run migrations and reinstall theme and branding if the
  container was recreated.
- Wings: download the new binary over wings/wings, restart Wings,
  and confirm the node shows online and consoles connect.
- Bedrock: reinstalling the server from the panel downloads the newest
  Bedrock Dedicated Server. Back up the world first. A new Bedrock
  version can change transport behavior, as 1.26 did with NetherNet.
- Theme: check ABGameTheme releases against your panel version before
  upgrading either one.

## Troubleshooting

### Login button does nothing, no error message

The panel JavaScript is probably corrupted, usually by editing bundles
with sed, or asset file permissions are wrong after copying files into
the container. Restore stock panel assets from the official image,
reinstall the theme from its .pteroext file, fix permissions with
chmod -R a+rX on public/assets, and hard-refresh the browser. Also
check that RECAPTCHA_ENABLED matches your setup; a half-configured
reCAPTCHA blocks login with a validation error.

### Dashboard error page after login

Read the panel log first. One real cause: a server row with an empty
uuidShort value crashes dashboard rendering. The fix is to set
uuidShort to the first segment of the server UUID in the database.
Do not guess; confirm from the log and the servers table.

### Console shows Offline but the server is running

The console websocket is failing. Check, in order:

1. allowed_origins in wings/config.yml contains the panel origin.
2. The node FQDN is the Wings hostname, SSL on, behind proxy on,
   daemon port 443.
3. https://wings.example.com/api/system returns 401, not 404 or 502.
4. cloudflared is running and the tunnel has both hostnames.
5. Wings was restarted after config changes.

### Terracotta error when joining Bedrock

Terracotta is the Bedrock client failing to connect. In this setup the
usual causes are:

1. Joining through a custom domain CNAME instead of the playit
   hostname. NetherNet does not support that yet. Use the playit
   hostname, port 19132.
2. Missing transport=nethernet or server-udp-ports=19132 in
   server.properties. Restart the server after changing them.
3. The playit tunnel is offline, points at the wrong local port, or is
   an old UDP-only tunnel. It must be a Bedrock tunnel showing
   NetherNet with signaling.
4. Client and server protocol versions do not match. Update the client
   or reinstall the server to the version your players use.
5. The Codespace is stopped. Start it, then start Wings, playit, and
   cloudflared again.

If nothing reaches the server console log during a join attempt, the
packet never arrived. That points at tunnel, hostname, or port, not at
the world or gamerules.

### Panel loads but is slow, or Minecraft lags

Check RAM first, then CPU. Lower view-distance and tick-distance on
Bedrock. On Java, reduce view distance and simulation distance before
adding performance plugins. A 2-core Codespace is fine for testing and
small groups; it is not a public server.

## Security

- Keep this repository private until you have reviewed every file.
- Never commit passwords, node tokens, tunnel credentials, playit
  secrets, .env files, database dumps, or world backups.
- Files with secrets get mode 600: docker-compose.yml, wings/config.yml,
  admin-credentials.txt, cloudflared credentials.
- Use a strong admin password and save it in a password manager.
- online-mode=false on Bedrock means unverified identity. Prefer an
  allow-list for private servers.
- Do not publish MariaDB, Redis, or the Wings API port directly.
  Cloudflare Tunnel and playit exist so you do not have to.
- Rotate any secret that ever appeared in a screenshot, log, or chat.

## Uninstall

Stop everything and remove containers and volumes:

    cd panel && docker compose down -v

Then stop Wings, playit, and cloudflared, delete the tunnel routes in
Cloudflare if you created them, and delete the local folder. The -v
flag deletes panel database volumes, so back up first if there is
anything you want to keep.

## Credits and licenses

- Pterodactyl Panel and Wings: open source, MIT license.
- ABGameTheme by AlexBZicker: open source, GPL-3.0.
- Cloudflare Tunnel and playit are third-party services with their
  own terms. This installer only downloads their official agents.
- Minecraft is a trademark of Mojang and Microsoft. This is an
  unofficial community installer, not affiliated with Mojang.

## GitHub Codespaces limits, in plain numbers

Verified from the official GitHub Docs billing page on 2026-12-21:
https://docs.github.com/en/billing/concepts/product-billing/github-codespaces

GitHub gives personal accounts a monthly included quota. Compute is
counted in core-hours: one hour on a 4-core machine uses 4 core-hours.
So the same quota lasts fewer wall-clock hours on a bigger machine.

| Plan | Included compute | Included storage |
| --- | --- | --- |
| GitHub Free | 120 core-hours/month | 15 GB-month |
| GitHub Pro | 180 core-hours/month | 20 GB-month |
| GitHub Student | Free GitHub Pro while you are a student, plus Pro-level Codespaces access, so plan on the Pro row: 180 core-hours/month | 20 GB-month |

What that means in real hours you can keep a codespace running:

| Machine | Free: 120 core-hours | Pro / Student: 180 core-hours |
| --- | --- | --- |
| 2-core | 120 / 2 = 60 hours | 180 / 2 = 90 hours |
| 4-core | 120 / 4 = 30 hours | 180 / 4 = 45 hours |
| 8-core | 120 / 8 = 15 hours | 180 / 8 = 22.5 hours |
| 16-core | 120 / 16 = 7.5 hours | 180 / 16 = 11.25 hours |
| 32-core | 120 / 32 = 3.75 hours | 180 / 32 = 5.625 hours |

Storage is GB-month, not a simple disk size. Example: keeping 15 GB
of codespace storage for a whole month uses 15 GB-month. Keeping
30 GB for half a month also uses about 15 GB-month. Stopped
codespaces still use storage quota while they exist. Delete codespaces
you no longer need.

Plain advice for this panel setup:

- 2-core is enough to test the panel and one small Bedrock server.
- 4-core is the sweet spot for panel + Wings + Bedrock with friends.
- 8-core and up burn quota fast. Use them for short sessions only.
- A free 4-core codespace gives about 30 running hours per month.
  That is roughly 1 hour per day, not a 24/7 server.
- Student or Pro on 4-core gives about 45 hours per month.
- If quota runs out and no payment method is on file, usage is blocked
  until the next billing cycle. Export changes to a branch first.
- Idle timeout and maximum session length still apply. When the
  codespace stops, panel, Wings, Minecraft, playit, and cloudflared
  stop too, and you must start them again after resume.

Student note: the GitHub Student Developer Pack lists free GitHub Pro
while you are a student and free Pro-level Codespaces access. Check
your current benefit at https://education.github.com/pack because
offers can change.
