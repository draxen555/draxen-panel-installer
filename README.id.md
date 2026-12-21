# Installer Panel Minecraft

**Bahasa / Language:** [Bahasa Indonesia](README.id.md) | [English](README.md)

Installer dan panduan praktis untuk menjalankan panel Minecraft dengan
nama dan domain kamu sendiri, tanpa fork panelnya. Branding tidak wajib.

Yang dipasang:

- Pterodactyl Panel stock 2.x dengan Docker Compose (panel, MariaDB, Redis)
- ABGameTheme, tema open source (GPL-3.0), teruji di Panel 2.0.0
- Wings, daemon Pterodactyl yang menjalankan server game
- Cloudflare Tunnel, supaya panel dan Wings punya hostname HTTPS publik
  tanpa membuka port masuk di mesin kamu
- playit, supaya pemain Minecraft bisa join dari internet
- Branding opsional: logo, wordmark, favicon, judul, teks footer kamu

![Dashboard](docs/screenshots/dashboard.png)

![Console MMA](docs/screenshots/console-mma.png)

![Terminal Codespace](docs/screenshots/codespace.png)

## Baca dulu

Proyek ini dibuat dan diuji di GitHub Codespaces (4 core, RAM 16 GB,
disk 32 GB). Bisa juga di VPS Linux biasa. Bedanya penting:

- Codespace berhenti saat idle dan ada batas sesi maksimum. Saat
  berhenti, panel, Wings, Minecraft, playit, dan cloudflared ikut
  berhenti. Pemain tidak bisa join ke Codespace yang berhenti.
- Kuota gratis Codespaces terbatas, dan mesin 4-core memakai
  core-hours lebih cepat daripada 2-core. Tabel lengkap di bawah.
- Proses yang dijalankan manual (Wings, playit, cloudflared) tidak
  restart sendiri sesudah Codespace restart. Jalankan lagi manual.
- Untuk server online 24/7, pakai VPS atau mesin rumah yang selalu
  menyala. Langkah installernya sama.

## Syarat

Kamu butuh:

1. Mesin Linux atau Codespace dengan Docker dan Docker Compose v2.
   Installer bisa memasang Docker dengan script resmi.
2. RAM minimal 4 GB untuk panel + Wings + satu server Bedrock.
   8 GB ke atas lebih nyaman. Server Java butuh RAM lebih besar.
3. Domain di Cloudflare, kalau mau hostname publik panel dan Wings
   seperti panel.example.com dan wings.example.com.
4. Akun playit.gg gratis, kalau pemain join dari luar jaringan kamu.
5. Bisa terminal dasar: cd, ls, edit file teks, baca log.

Kamu tidak perlu membuka port masuk kalau pakai Cloudflare Tunnel
untuk panel/Wings dan playit untuk Minecraft. Itu inti setup ini:
jalan di balik NAT, di Codespaces, dan di internet rumah.

## Mulai cepat

Clone repo ini, lalu jalankan installer:

    git clone https://github.com/draxen555/draxen-panel-installer.git
    cd draxen-panel-installer
    chmod +x install.sh
    ./install.sh

Installer bertanya dulu dan tidak memasang apa pun sebelum kamu
konfirmasi ringkasannya:

- Bahasa installer: English atau Bahasa Indonesia
- Domain panel, domain Wings, domain Minecraft (dokumentasi saja)
- Nama Cloudflare Tunnel, username admin, email admin, nama panel,
  timezone
- Pasang ABGameTheme, branding opsional, Cloudflare Tunnel, playit,
  dan Wings atau tidak

Lalu installer membuat password database, Redis, dan admin secara acak
di mesin kamu, menulis panel/docker-compose.yml mode 600, menyalakan
container, migrasi database, membuat user admin, dan menulis login
admin ke admin-credentials.txt (mode 600). Buka file itu, simpan
password di password manager, lalu hapus filenya.

Tidak ada password, token, atau secret yang masuk repo ini.

## Cloudflare Tunnel dan DNS

Panel jalan di port lokal 8080, Wings di port lokal 8081. Cloudflare
Tunnel mempublikasikan keduanya lewat HTTPS tanpa port masuk.

1. Login dan buat tunnel bernama (nama bebas, contoh mypanel):

       ./cloudflared tunnel login
       ./cloudflared tunnel create mypanel

2. Arahkan dua hostname kamu ke tunnel. DNS dibuat otomatis:

       ./cloudflared tunnel route dns mypanel panel.example.com
       ./cloudflared tunnel route dns mypanel wings.example.com

3. Tulis ~/.cloudflared/config.yml dari template
   examples/cloudflared-config.example.yml:

       tunnel: <id-tunnel-kamu>
       credentials-file: /home/kamu/.cloudflared/<id-tunnel-kamu>.json
       ingress:
         - hostname: panel.example.com
           service: http://127.0.0.1:8080
         - hostname: wings.example.com
           service: http://127.0.0.1:8081
         - service: http_status:404

4. Validasi dan jalankan:

       ./cloudflared tunnel ingress validate
       ./cloudflared tunnel run mypanel

5. Cek hostname:

       curl -I https://panel.example.com/auth/login   # harap 200
       curl -I https://wings.example.com/api/system   # harap 401

   401 dari Wings itu benar. Artinya Wings terjangkau dan menolak
   request tanpa autentikasi, memang begitu seharusnya.

File credentials tunnel adalah secret. Jangan commit, jangan paste ke
chat, jangan masukkan screenshot.

Jangan pakai quick tunnel trycloudflare, forwarded port Codespaces,
atau proxy TCP acak untuk panel/Wings. Cookie dan websocket rusak.
Cloudflare Tunnel bernama adalah jawaban yang membosankan dan jalan.

## Setup node dan Wings

Panel saja tidak bisa menjalankan server. Wings yang menjalankan.

1. Login panel sebagai admin.
2. Di admin area buat Location, contoh short code mypanel.
3. Buat Node di location itu:
   - FQDN: wings.example.com
   - Communicate over SSL: yes
   - Behind proxy: yes
   - Daemon port: 443 (Cloudflare Tunnel mengakhiri TLS lalu
     meneruskan ke Wings lokal 8081)
   - SFTP port: 2022
   - Memory dan disk: isi batas nyata mesin kamu.
4. Di tab Configuration node, salin config ke wings/config.yml,
   mode 600. Isinya token node. Perlakukan seperti password.
5. Di wings/config.yml pastikan:
   - api.port: 8081
   - remote: http://127.0.0.1:8080
   - allowed_origins berisi origin panel kamu, contoh
     allowed_origins: [https://panel.example.com]

   Baris allowed_origins wajib. Tanpa itu websocket console browser
   ditolak dan semua server terlihat Offline padahal jalan. Ini
   masalah console Wings paling umum di setup ini.

6. Jalankan Wings:

       sudo ./wings/wings --config wings/config.yml

7. Buat allocation di node, contoh 0.0.0.0 port 19132 untuk Bedrock
   atau 25565 untuk Java. Allocation adalah port di dalam mesin.
   Port join publik datang dari playit.

## Membuat server Minecraft

Di admin area buat server untuk user kamu, pilih node, allocation,
dan egg:

- Bedrock: egg Minecraft Bedrock, mengunduh Bedrock Dedicated Server
  terbaru dari Mojang saat install.
- Java: egg Paper/Purpur untuk plugin, atau vanilla.

Bedrock minimal RAM 1-2 GB, Java 2-4 GB. Start server, tunggu console
bilang server started, ketik list. Harus dibalas jumlah pemain,
contoh 0/20. Kalau input console mati dan status Offline, websocket
rusak. Cek allowed_origins dulu.

## Bedrock dan playit (penting, ini berubah)

Bedrock Dedicated Server 1.26 tidak lagi memakai transport RakNet
UDP saja. Sekarang NetherNet: butuh TCP dan UDP di port yang sama
plus layanan signaling. Dua akibat yang mengejutkan semua orang:

1. Di server.properties wajib:

       server-port=19132
       server-udp-ports=19132
       transport=nethernet

2. CNAME domain custom ke hostname playit belum jalan untuk
   NetherNet. Pemain wajib join pakai hostname playit itu sendiri,
   contoh tunnel-kamu.tun.ply.gg port 19132. Join lewat
   mc.example.com gagal error Terracotta walau DNS benar.

Setup playit:

1. Jalankan ./playit sekali, claim agent di akun playit kamu.
2. Buat tunnel Minecraft Bedrock ke 127.0.0.1:19132.
3. Pastikan tunnel ONLINE dan tipe NetherNet with signaling.
4. Beri pemain hostname playit dan port 19132.

Contoh server.properties teruji ada di examples/server.properties.bedrock.

- online-mode=false membuat pemain tanpa login Xbox bisa masuk.
  Risikonya identitas tidak terverifikasi, nama bisa dipalsukan.
  Pakai allow-list atau online-mode=true kalau itu penting.
- keepinventory, command block mati, tidur satu orang, PvP mati
  diatur gamerule dan pvp=false. Perintahnya di file contoh.
- view-distance=16 dan tick-distance=4 menjaga beban mob/chunk.
  Bedrock vanilla tidak punya mob cap ala Paper.
- Hanya client yang protokolnya cocok dengan versi server yang bisa
  join. Bedrock vanilla tidak punya ViaVersion.

## Server Java

Java lebih sederhana. Paper dengar TCP 25565. Buat tunnel playit
Minecraft Java ke 127.0.0.1:25565, beri pemain hostname playit.
Domain custom bisa untuk Java dengan record SRV, karena client Java
membaca SRV. Client Bedrock tidak, makanya trik domain Bedrock gagal.

## Crossplay Java + Bedrock

Crossplay artinya satu server Java yang bisa dimasuki pemain Bedrock.
Stack umumnya:

- Paper, server Java dengan API plugin
- Geyser, plugin penerjemah protokol Bedrock ke Java
- Floodgate, plugin agar pemain Bedrock join tanpa akun Java,
  memakai identitas Xbox

Langkah:

1. Buat server Paper dengan dua allocation: 25565 Java, 19132 Bedrock.
2. Unduh Geyser dan Floodgate dari situs resminya, taruh jar di
   folder plugins. Pakai build Paper/Spigot.
3. Start server sekali agar plugin menulis config.
4. Di config Geyser set port Bedrock 19132 dan auth-type floodgate.
   Contoh: examples/geyser-config.example.yml dan
   examples/floodgate-config.example.yml. File key Floodgate rahasia.
5. Buat dua tunnel playit: Java ke 25565, Bedrock ke 19132.
6. Tes satu client Java dan satu Bedrock sebelum undang semua orang.
   Cek skin, inventory, movement, bukan cuma login.

Batas jujur: crossplay itu terjemahan, bukan sulap. Mekanik Java,
redstone, dan combat terasa beda untuk pemain Bedrock. Kalau grup
kamu Bedrock saja, server Bedrock native lebih simpel dan cepat.

## Port ringkas

| Layanan | Port lokal | Jalur publik |
| --- | --- | --- |
| Panel | 8080 TCP | Cloudflare Tunnel HTTPS |
| Wings API dan websocket console | 8081 TCP | Cloudflare Tunnel HTTPS |
| SFTP Wings | 2022 TCP | Lokal atau tunnel sendiri, opsional |
| Bedrock NetherNet | 19132 TCP + UDP | Tunnel playit Bedrock |
| Java | 25565 TCP | Tunnel playit Java |
| MariaDB dan Redis | Container saja | Jangan pernah dipublikasikan |

## Tema dan branding opsional

ABGameTheme tema open source asli. Pasang file .pteroext dari admin
Extensions lalu aktifkan. Lisensi dan atribusi di source jangan
dihapus. Sama untuk Pterodactyl: ganti teks UI boleh, hapus file
lisensi tidak.

Branding opsional sengaja membosankan: script kecil branding/branding.js
mengganti teks tampil, judul, logo, footer, plus gambar di branding/.
Muat dari template wrapper Blade sebelum tag penutup body, lalu:

    docker compose exec panel php artisan view:clear

Dua peringatan dari pengalaman nyata:

1. Jangan sed bundle JavaScript panel/tema untuk ganti teks brand.
   Identifier rusak dan form login mati diam-diam tanpa error.
2. Recreate container panel menghapus file tema, branding, favicon,
   dan edit template. Sesudah recreate, pasang ulang tema dan
   branding, bersihkan cache. Database dan server tetap aman.

## Backup dan restore

Backup tiga hal, dan tes restore sebelum butuh:

1. Database panel: jalankan examples/backup.sh dari folder installer.
2. File server dan world: backup per server di panel, atau salin
   wings/volumes saat server berhenti.
3. Config lokal: panel/docker-compose.yml, wings/config.yml, config
   cloudflared. Isinya secret, enkripsi backupnya.

Restore kebalikannya: panel baru dengan compose sama, import dump SQL
dengan examples/restore.sh, pulihkan volumes dan config mode 600,
jalankan Wings, cloudflared, playit, cek console dan list tiap server.

Jangan commit backup, world, dump, atau config ke git. .gitignore
repo ini sudah memblokir kecelakaan yang umum.

## Update

- Panel: cd panel && docker compose pull && docker compose up -d,
  lalu migrasi dan pasang ulang tema/branding bila container recreate.
- Wings: unduh binary baru menimpa wings/wings, restart Wings.
- Bedrock: reinstall server dari panel mengunduh Bedrock terbaru.
  Backup world dulu. Versi baru bisa mengubah transport, seperti
  1.26 dengan NetherNet.
- Tema: cek rilis ABGameTheme terhadap versi panel sebelum upgrade.

## Troubleshooting

### Tombol login tidak bereaksi, tanpa error

JavaScript panel kemungkinan rusak, biasanya karena edit bundle pakai
sed, atau izin file aset salah sesudah copy ke container. Pulihkan
aset stock dari image resmi, pasang ulang tema dari .pteroext,
perbaiki izin chmod -R a+rX public/assets, hard-refresh browser.
Cek juga RECAPTCHA_ENABLED; reCAPTCHA setengah konfigurasi memblokir
login dengan error validasi.

### Dashboard error sesudah login

Baca log panel dulu. Satu penyebab nyata: baris server dengan
uuidShort kosong membuat render dashboard crash. Perbaikannya isi
uuidShort dengan segmen pertama UUID server di database.

### Console Offline padahal server jalan

Websocket console gagal. Cek berurutan:

1. allowed_origins di wings/config.yml berisi origin panel.
2. FQDN node hostname Wings, SSL on, behind proxy on, daemon 443.
3. https://wings.example.com/api/system balas 401, bukan 404/502.
4. cloudflared jalan dan tunnel punya dua hostname.
5. Wings direstart sesudah ubah config.

### Error Terracotta saat join Bedrock

Terracotta artinya client Bedrock gagal connect. Penyebab umumnya:

1. Join lewat CNAME domain custom, bukan hostname playit. NetherNet
   belum mendukung itu. Pakai hostname playit port 19132.
2. transport=nethernet atau server-udp-ports=19132 belum ada di
   server.properties. Restart server sesudah mengubah.
3. Tunnel playit offline, port lokal salah, atau tunnel UDP lama.
   Harus tunnel Bedrock NetherNet with signaling.
4. Versi protokol client dan server tidak cocok.
5. Codespace berhenti. Start, lalu jalankan Wings, playit, cloudflared.

Kalau tidak ada apa pun di log console saat join, paket tidak pernah
sampai. Itu masalah tunnel, hostname, atau port, bukan world/gamerule.

### Panel lambat atau Minecraft lag

Cek RAM lalu CPU. Turunkan view-distance dan tick-distance Bedrock.
Di Java turunkan view dan simulation distance sebelum plugin performa.
Codespace 2-core cukup untuk tes dan grup kecil, bukan server publik.

## Keamanan

- Repo tetap private sampai semua file kamu periksa.
- Jangan commit password, token node, credentials tunnel, secret
  playit, .env, dump database, atau backup world.
- File secret mode 600: docker-compose.yml, wings/config.yml,
  admin-credentials.txt, credentials cloudflared.
- Password admin kuat, simpan di password manager.
- online-mode=false Bedrock berarti identitas tidak terverifikasi.
  Lebih aman allow-list untuk server private.
- Jangan publikasikan MariaDB, Redis, atau port API Wings langsung.
- Rotasi secret yang pernah muncul di screenshot, log, atau chat.

## Uninstall

    cd panel && docker compose down -v

Lalu hentikan Wings, playit, cloudflared, hapus route tunnel di
Cloudflare, hapus folder lokal. Flag -v menghapus volume database
panel, jadi backup dulu kalau ada yang mau disimpan.

## Limit GitHub Codespaces, angka jelasnya

Diverifikasi dari dokumentasi resmi GitHub pada 2026-12-21:
https://docs.github.com/en/billing/concepts/product-billing/github-codespaces

Akun personal GitHub dapat kuota bulanan. Compute dihitung core-hours:
satu jam di mesin 4-core memakai 4 core-hours. Kuota yang sama habis
lebih cepat di mesin lebih besar.

| Plan | Compute termasuk | Storage termasuk |
| --- | --- | --- |
| GitHub Free | 120 core-hours/bulan | 15 GB-month |
| GitHub Pro | 180 core-hours/bulan | 20 GB-month |
| GitHub Student | GitHub Pro gratis selama jadi pelajar, plus akses Codespaces level Pro, jadi hitung baris Pro: 180 core-hours/bulan | 20 GB-month |

Artinya dalam jam nyata codespace bisa jalan:

| Mesin | Free: 120 core-hours | Pro / Student: 180 core-hours |
| --- | --- | --- |
| 2-core | 120 / 2 = 60 jam | 180 / 2 = 90 jam |
| 4-core | 120 / 4 = 30 jam | 180 / 4 = 45 jam |
| 8-core | 120 / 8 = 15 jam | 180 / 8 = 22,5 jam |
| 16-core | 120 / 16 = 7,5 jam | 180 / 16 = 11,25 jam |
| 32-core | 120 / 32 = 3,75 jam | 180 / 32 = 5,625 jam |

Storage itu GB-month, bukan ukuran disk sederhana. Contoh: simpan
15 GB storage codespace sebulan penuh memakai 15 GB-month. Simpan
30 GB selama setengah bulan juga sekitar 15 GB-month. Codespace yang
berhenti tetap memakai kuota storage selama masih ada. Hapus codespace
yang tidak dipakai.

Saran awam untuk setup panel ini:

- 2-core cukup tes panel dan satu server Bedrock kecil.
- 4-core titik manis panel + Wings + Bedrock main dengan teman.
- 8-core ke atas boros kuota. Pakai untuk sesi pendek saja.
- Free 4-core sekitar 30 jam jalan per bulan, kira-kira 1 jam per
  hari, bukan server 24/7.
- Student atau Pro 4-core sekitar 45 jam per bulan.
- Kuota habis dan tidak ada metode pembayaran: pemakaian diblokir
  sampai siklus billing berikutnya. Export perubahan ke branch dulu.
- Idle timeout dan batas sesi maksimum tetap berlaku.

Catatan Student: GitHub Student Developer Pack mencantumkan GitHub
Pro gratis selama jadi pelajar dan akses Codespaces level Pro gratis.
Cek benefit terkinimu di https://education.github.com/pack karena
penawaran bisa berubah.

## Kredit dan lisensi

- Pterodactyl Panel dan Wings: open source, lisensi MIT.
- ABGameTheme oleh AlexBZicker: open source, GPL-3.0.
- Cloudflare Tunnel dan playit layanan pihak ketiga dengan ketentuan
  masing-masing. Installer ini hanya mengunduh agent resminya.
- Minecraft merek dagang Mojang dan Microsoft. Installer komunitas
  tidak resmi, tidak berafiliasi dengan Mojang.
