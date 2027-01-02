# Streamly Gate untuk Linux

Streamly Gate menghubungkan beberapa browser ke [Streamly Host](../desktop/host/README.md) pada subnet IPv4 yang sama dengan mesin Linux. Pengguna dapat membuka layar host yang berbeda secara bersamaan. Gateway memakai Blood untuk HTTP, daftar Host, signaling dan relay UDP. [Lapisan native Linux](native/tls.c) menghubungkan Blood ke OpenSSL dan fungsi sistem Linux. Gateway tidak memerlukan Node.js atau Tailscale.

## Dashboard Blood dan WebAssembly

[Dashboard](frontend/dashboard.blood) memakai `ui.App` untuk menangani input dan memvalidasi formulir Host. Sidebar menampilkan nama lengkap dan alamat IP yang diizinkan server. [Surface](frontend/surface.blood) menghubungkannya ke `ui.web`. Browser mengambil `surface.wasm`, adapter browser dari paket Blood dan daftar `/hosts.json` setelah login HTTPS. [Bridge](frontend/bridge.js) meneruskan tindakan dari Wasm ke endpoint yang sama. Memilih Host membuka viewer WebRTC bersama dari aplikasi Host.

## Status dan identitas Host

Gateway memeriksa Host terdaftar melalui TCP 7445 di latar belakang dan menunggu lima detik setelah satu putaran. Dashboard dan [Viewer macOS](../desktop/viewer/README.md#gateway) mengambil status melalui `/status.json` sesuai hak akses. Status dipakai mencakup permintaan yang menunggu persetujuan dan sesi relay serta sesi langsung yang didaftarkan Viewer di Gateway ini.

Daftarkan Host di LAN tepercaya. Gateway menyimpan kunci publik dari pemeriksaan bertanda tangan pertama di `gateway-hosts.json.identity` (atau nama `HOSTS_FILE` dengan akhiran `.identity`). Cadangkan bersama daftar Host. Saat alamat berubah, Gateway mencari layanan Bonjour milik kunci itu melalui mDNS di subnet yang sama dan memverifikasi tanda tangan baru. Alamat pendaftaran tetap menjadi acuan penugasan pengguna. Jika muncul **Identitas berubah**, periksa perangkat sebelum menghapus dan mendaftarkan ulang Host. Host tanpa dukungan tanda tangan hanya bisa dihubungi di alamat terdaftar dengan persetujuan manual.

Pemulihan sesi Viewer memakai challenge baru dan izin Auto-connect yang sudah disetujui Host. Gateway memeriksa hak akses pada setiap permintaan. Setelah upgrade, aktifkan login otomatis hanya pada akun yang memang digunakan oleh Viewer karena login baru mengakhiri sesi akun sebelumnya.

## Koneksi langsung dan Wake on LAN

Viewer macOS memeriksa LAN lalu Tailscale sebelum memakai relay. Host yang diperbarui menyertakan IPv4 Tailscale aktif pada respons status LAN bertanda tangan. Gateway sendiri cukup terhubung ke LAN. Dashboard web tetap memakai relay.

Untuk jalur langsung, Viewer memverifikasi kunci Host dan meminta slot melalui `POST /direct`. Gateway memeriksa akun, penugasan Host dan kunci. Slot ini juga mencegah sesi relay bersamaan. Viewer memperbarui izin lewat `POST /direct/renew` setiap lima detik dan menutup sesi jika pembaruan gagal. Slot dilepas lewat `/stop` atau kedaluwarsa setelah 20 detik tanpa pembaruan. Media langsung tidak melewati Gateway. Host tetap mengatur persetujuan lokal dan Auto-connect.

Setelah memverifikasi Host, Gateway membaca MAC dari tabel ARP di antarmuka LAN dan menyimpannya dalam berkas identitas. Lindungi berkas ini seperti daftar Host. Untuk Host offline yang memiliki MAC, tombol **Bangunkan** di dashboard atau Viewer memanggil `POST /wake` dengan alamat pendaftaran. Gateway memeriksa akses akun dan mengirim satu paket UDP ke port 9 pada alamat broadcast subnet. Jeda antarpermintaan untuk Host yang sama adalah 10 detik. Pastikan jaringan mengizinkan broadcast dan perangkat mendukung bangun melalui jaringan.

## Preferensi Viewer

Gateway menyimpan preferensi per akun dan per alamat pendaftaran Host di `gateway-hosts.json.preferences` (atau `HOSTS_FILE` dengan akhiran `.preferences`). Cadangkan berkas ini bersama daftar Host dan identitasnya. Perubahan alamat melalui mDNS mempertahankan preferensi. Menghapus Host membersihkan pengaturannya untuk semua akun. Menghapus akun membersihkan pengaturan akun itu.

Viewer mengambil `GET /preferences.json` saat login dan saat menyegarkan daftar Host. `POST /preferences` menerima JSON berisi `slot` dan `options` serta memerlukan Origin gateway. Server selalu memakai akun dari sesi dan memeriksa penugasan Host. Nilai layar 0 mengikuti gateway, 1 mengaktifkan Match Screen, dan 2 hingga 5 memilih 1440 × 900, 1280 × 720, 1600 × 900 atau 1920 × 1080. FPS dan bitrate 0 mengikuti Host. Untuk volume dan arah gulir, nilai 255 mengikuti Host.

## Membangun di Linux

Kedua target menghasilkan biner ELF statis dengan musl, OpenSSL dan seluruh aset web tertanam. Server tujuan tidak perlu memasang glibc, musl, OpenSSL atau pemuat dinamis.

Di mesin build, siapkan Blood 0.0.23, Clang 19 atau lebih baru dengan dukungan `#embed`, LLD, binutils, Perl, Make, curl, tar, header kernel Linux dan `musl-dev` untuk arsitektur tujuan. Berikut contoh untuk build native di Debian dengan LLVM 19.

```sh
sudo apt-get install clang-19 lld-19 binutils make perl curl ca-certificates musl-dev linux-libc-dev
export PATH="/usr/lib/llvm-19/bin:$PATH"
```

Untuk server Intel atau AMD 64-bit, jalankan dari akar workspace.

```sh
./apps/gateway/build.sh --target linux-x86_64
file dist/linux-x86_64/streamly-gate
```

Setiap perintah menghasilkan **satu biner**. Pilih sesuai arsitektur server tujuan yang ditampilkan oleh `uname -m`.

| Tujuan | Perintah | Hasil |
| --- | --- | --- |
| Linux x86_64 (Intel/AMD) | `./apps/gateway/build.sh --target linux-x86_64` | `dist/linux-x86_64/streamly-gate` |
| Linux aarch64 (ARM64) | `./apps/gateway/build.sh --target linux-arm64` | `dist/linux-arm64/streamly-gate` |
| Sama dengan mesin build | `./apps/gateway/build.sh` | `./streamly-gate` |

### Build lintas arsitektur

Untuk membangun x86_64 dari Linux ARM64 pada Debian, sediakan paket `musl-dev:amd64` dan header UAPI dari `linux-libc-dev-amd64-cross`. Untuk arah sebaliknya gunakan `musl-dev:arm64` dan `linux-libc-dev-arm64-cross`. Jika memakai sysroot terpisah, atur `BLOOD_MUSL_SYSROOT` ke jalur absolut yang memuat header, berkas startup dan arsip musl serta header kernel untuk target tersebut. Skrip mendukung tata letak multiarch Debian dan sysroot dengan `usr/include` serta `usr/lib`.

[Build OpenSSL](build-openssl.sh) memakai sumber OpenSSL 3.5.10 yang sama dengan paket RTC dan memeriksa SHA-256 sebelum kompilasi. Jika arsip belum ada di `packages/rtc/.rtc-deps/src/`, skrip akan mengunduhnya. Hasil kompilasi disimpan per arsitektur di `.blood/gateway-musl/`. Bersihkan cache ini setelah mengganti toolchain atau memperbarui header musl.

Skrip membangun `streamlygateweb` menjadi WebAssembly, lalu menanamkan Wasm, HTML, JavaScript, shader dan viewer WebRTC ke dalam biner. Jalankan ulang skrip setelah perubahan frontend, viewer atau pembaruan pustaka statis. Perintah `blood build streamlygate.main` saja melewatkan pengemasan dan pemilihan target musl.

## Memindahkan ke server

Salin hanya `streamly-gate` sesuai arsitektur CPU server. Jika izin eksekusi hilang saat penyalinan, jalankan `chmod +x ./streamly-gate`. Sebelum menyalin, Anda dapat memeriksa kedua berkas di mesin build.

```sh
file dist/linux-*/streamly-gate
readelf -W -l -d -V dist/linux-x86_64/streamly-gate
readelf -W -l -d -V dist/linux-arm64/streamly-gate
```

Skrip build memeriksa arsitektur dan menolak berkas yang memiliki segmen `INTERP`, dependensi `NEEDED` atau referensi versi `GLIBC_`. Biner tetap memerlukan kernel Linux yang kompatibel.

Service menyajikan aset dari memori tanpa ekstraksi ke disk. Server tidak membutuhkan checkout repositori, direktori frontend, Blood, Node.js, perintah `openssl` atau desktop.

## Memasang sebagai service systemd

Jika versi lama masih terpasang, hentikan dan nonaktifkan unit lama terlebih dahulu. Cadangkan direktori data dan konfigurasi sebelumnya. Untuk mengimpor akun, sertifikat, dan daftar Host, salin berkas yang tercantum di bawah ke direktori privat tempat Anda menjalankan installer pertama kali. Salin pengaturan service ke `/etc/streamly-gate.env` bila perlu. Installer tidak memindahkan data dari layanan lama. Jika identitas Host berubah, verifikasi perangkat sebelum mendaftarkannya kembali.

Hentikan gateway manual sebelum memasang service agar port bebas. Dari direktori privat tepercaya yang berisi biner dan data lama (jika ada), jalankan perintah berikut.

```sh
./streamly-gate install
```

Installer tertanam memerlukan systemd aktif, shell Linux, utilitas GNU standar dan `useradd`. Pengguna biasa akan diminta autentikasi melalui `sudo`. Jika sudo tidak tersedia, jalankan sebagai root. Installer menyalin biner ke `/usr/local/bin/streamly-gate`, memasang `/etc/systemd/system/streamly-gate.service`, mengaktifkan autostart dan langsung menjalankan service sebagai pengguna sistem `streamly-gate`. Jika proses gagal, systemd mencoba lagi setelah 10 detik.

Jika belum ada akun, terminal meminta email admin, kata sandi minimal 15 karakter (maksimal 255 byte UTF-8) dan konfirmasi. Kata sandi tidak ditampilkan. Gunakan terminal interaktif, termasuk saat memperbarui service lama yang belum memiliki akun. Installer mempertahankan akun saat dijalankan ulang.

Saat instalasi pertama, installer menyalin `gateway-cert.pem`, `gateway-key.pem`, `gateway-admin`, `gateway-users.json`, `gateway-hosts.json`, `gateway-hosts.json.identity` dan `gateway-hosts.json.preferences` yang tersedia dari direktori kerja ke `/var/lib/streamly-gate/`. Berkas `gateway-admin` menyimpan email, salt acak dan hasil PBKDF2-HMAC-SHA256 dengan 600.000 iterasi. Simpan cadangan privat. Service menggunakan akun utama dan pengguna yang didaftarkan admin. Service mengabaikan `PASSWORD` serta `gateway-password`. Service tidak akan berjalan jika akun hilang atau rusak.

Buka URL HTTPS dari log, periksa sidik jari sertifikat dan masuk dengan email dan kata sandi. Sesi browser berakhir setelah delapan jam, login baru dengan akun yang sama, pengaturan ulang kata sandi, restart, atau saat Anda memilih **Keluar**.

```sh
systemctl status streamly-gate.service
sudo journalctl -u streamly-gate.service -n 30
```

Untuk konfigurasi khusus, tulis satu `NAMA=nilai` per baris di `/etc/streamly-gate.env` milik root dengan izin `0600`, lalu jalankan `sudo systemctl restart streamly-gate.service`. Service tidak mewarisi variabel terminal. Gunakan jalur yang dapat dibaca akun service di luar direktori home. Service menyimpan data di `/var/lib/streamly-gate/`.

Untuk memperbarui, jalankan `./streamly-gate install` dari direktori unduhan versi baru. Perintah ini mengganti biner dan unit lalu memulai ulang service tanpa menyalin ulang data. Untuk menghentikan dan menonaktifkan autostart, jalankan `sudo systemctl disable --now streamly-gate.service`.

## Menjalankan secara manual

Di server Linux dengan IPv4 LAN aktif, jalankan sebagai pengguna biasa dari direktori privat yang dapat ditulis. Gunakan direktori kerja yang sama setiap kali memulai service.

```sh
./streamly-gate
```

Gateway memilih IPv4 privat pertama yang memenuhi syarat, membuka TCP dan UDP 8443, lalu menampilkan URL HTTPS beserta sidik jari SHA-256 sertifikat. Buka URL itu di browser. Untuk membuat akun email pada mode manual, jalankan `./streamly-gate init-admin` sebelum memulai gateway. Tanpa akun, mode manual memakai nama pengguna **gateway**. Baca kata sandinya di terminal lain pada server dengan `cat gateway-password` dari direktori yang sama.

| Berkas di direktori kerja | Kegunaan |
| --- | --- |
| `gateway-cert.pem` | Sertifikat TLS mandiri, berlaku 365 hari |
| `gateway-key.pem` | Kunci privat sertifikat |
| `gateway-admin` | Akun admin pertama untuk login email |
| `gateway-users.json` | Pengguna tambahan, verifikasi kata sandi, peran dan penugasan host |
| `gateway-password` | Kata sandi acak khusus mode manual tanpa akun admin |
| `gateway-hosts.json` | Daftar Host, dibuat saat pertama kali diubah |

Berkas privat dibuat dengan izin `0600`. Simpan kunci privat dan kata sandi di server. Browser dapat menampilkan peringatan karena sertifikat ditandatangani sendiri. Cocokkan sidik jari sertifikat dengan yang tampil di terminal server sebelum memasukkan kata sandi. Untuk akses rutin dari internet, gunakan sertifikat yang dipercaya browser.

Gateway memakai kembali pasangan TLS yang ada. Jika hanya satu berkas tersisa atau pasangan tidak cocok, startup gagal tanpa menimpa berkas. Pulihkan pasangan dari cadangan. Untuk memperbarui sertifikat mandiri saat kedaluwarsa atau alamat berubah, hentikan gateway, pindahkan **kedua** berkas PEM ke direktori cadangan privat, lalu jalankan kembali dan periksa sidik jari baru.

### Pengaturan opsional

- `LAN_IP` memilih antarmuka jika server memiliki beberapa jaringan. `PORT` mengubah nomor port TCP dan UDP.
- `PUBLIC_IP` dan nama DNS dari `ORIGIN` ikut dimasukkan ke sertifikat mandiri jika sudah ditentukan saat pembuatannya.
- `CERT` dan `KEY` harus ditentukan bersama. Gateway memuat sertifikat dan kunci dari jalur tersebut. Jika keduanya belum ada, gateway membuat pasangan mandiri di sana. Direktori induk harus tersedia.
- Pada mode manual tanpa akun admin, `PASSWORD` menggantikan kata sandi berkas. Gunakan minimal 24 karakter ASCII tanpa spasi. Tanpa pengaturan ini, gateway memakai `gateway-password`.
- `HOSTS_FILE` menentukan lokasi daftar Host. Arahkan ke berkas JSON lama jika perlu mempertahankan data instalasi sebelumnya.

Contoh ini memakai nama DNS dan pasangan TLS yang sudah tersedia.

```sh
LAN_IP=192.168.1.10 ORIGIN=https://layar.example.org:8443 \
CERT=/etc/gateway/fullchain.pem KEY=/etc/gateway/key.pem ./streamly-gate
```

## Pengguna dan hak akses

Masuk sebagai admin, buka **Pengguna**, lalu pilih **Tambah pengguna**. Isi email dan kata sandi awal sepanjang minimal 15 karakter. Pilih peran, centang host jika perlu, lalu klik **Daftarkan pengguna**.

| Peran | Hak akses |
| --- | --- |
| Admin | Mengakses semua host, mendaftarkan dan menghapus host, serta mengelola pengguna lain. |
| Staff | Hanya melihat dan membuka host yang diberikan admin. Jika tidak ada host yang dicentang, daftar kosong. |

Untuk mengubah penugasan, pilih pengguna, ubah centang host, lalu klik **Simpan perubahan**. Biarkan kata sandi kosong jika tidak ingin menggantinya. Admin pertama dan akun yang sedang digunakan tidak bisa diubah atau dihapus dari menu ini. Untuk menghapus akun lain, pilih **Hapus pengguna** dan konfirmasi.

Server memeriksa hak akses pada setiap permintaan. Perubahan pada akun memutus koneksi layar pengguna tersebut. Pilih **Muat ulang daftar host** untuk memperbarui sidebar staff. Menghapus host juga menghapus semua penugasannya. Jika IP digunakan kembali, admin harus memberikan akses lagi. Host tetap menentukan izin melihat atau mengendalikan layar.

## Sesi layar bersamaan

Setiap host dapat melayani satu sesi layar. Contohnya, saat pengguna pertama menunggu persetujuan atau menonton Mac Studio, pengguna kedua bisa langsung membuka Mac mini. Permintaan kedua ke host yang sama menerima pesan **Host sedang dipakai**. Semua sesi menggunakan nomor port TCP dan UDP yang sama. Tidak diperlukan aturan penerusan port tambahan.

**Putuskan** mengakhiri sesi yang sedang dibuka. Logout atau pencabutan akses menutup sesi milik pengguna terkait. Menghapus host memutus sesi host tersebut. Sesi lain tetap berjalan. Permintaan persetujuan dilepas setelah 55 detik dan rute yang sudah aktif dilepas setelah 30 detik tanpa paket dari browser. Kapasitas total bergantung pada bandwidth dan sumber daya server.

## Membuka layar

1. Aktifkan **Remote** di Mac. Pastikan Linux bisa mencapai Mac pada TCP 7445 dan UDP dinamis untuk WebRTC. Gunakan LAN tepercaya karena signaling antara gateway dan Mac memakai HTTP.
2. Sebagai admin, buka dashboard dan isi nama tampilan serta IPv4 privat Mac. Klik **Daftarkan**. IP yang sama memperbarui nama. **Hapus** juga memutus sesi Host tersebut.
3. Klik nama Host di sidebar. Di Mac, setujui **View only** atau **Allow control** dalam 45 detik. Mac melihat IP gateway sehingga pemilik Mac perlu memastikan siapa yang meminta akses. Setelah disetujui, video otomatis tampil. Klik **Putuskan** lalu gunakan tombol kembali browser untuk memilih Host lain. Jika browser hilang, relay dilepas setelah 30 detik tanpa paket browser.

## Akses dari luar

Tambahkan `export PUBLIC_IP=203.0.113.10` sebelum menjalankan program. Ganti dengan IPv4 publik router. Arahkan DNS publik ke IP tersebut dan gunakan DNS lokal untuk mengarahkan nama yang sama ke LAN_IP. Jika IP publik berubah, perbarui DNS dan PUBLIC_IP lalu mulai ulang gateway.

Teruskan **TCP 8443** (HTTPS) dan **UDP 8443** (WebRTC) ke 192.168.1.10 dengan nomor port yang sama. Sesuaikan keduanya jika PORT berubah. Batasi sumber di firewall bila memungkinkan. Biarkan TCP 7445 dan port Mac hanya di LAN. Gunakan akun staff terpisah dan berikan akses hanya ke host yang dibutuhkan. Klik **Keluar** di sidebar setelah selesai.

Gateway mengganti kandidat ICE Host dengan IP gateway untuk klien LAN atau IP publik untuk klien luar. Video, audio dan input lewat relay UDP yang sama. Browser harus memakai IPv4 sumber yang sama untuk HTTPS dan UDP. Proxy HTTP, jaringan yang memblokir UDP, atau CGNAT tanpa penerusan port dari ISP dapat menghalangi sesi. Tidak ada fallback TURN.

## Pengujian

Jalankan `blood check` dan `blood test -k gateway` untuk menguji nama sertifikat, persistensi kata sandi, batas subnet, penyimpanan, format HTTP, aset Wasm, tampilan desktop dan ponsel, penyesuaian SDP serta pemilihan alamat UDP. Untuk uji router, gunakan browser dari jaringan seluler, setujui sesi di Mac dan periksa gambar bergerak serta input jika diizinkan.
