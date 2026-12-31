# Gateway Linux

Gateway menghubungkan satu browser ke satu [BloodRTC Host](../desktop/host/README.md) pada subnet IPv4 yang sama dengan mesin Linux. Daftarkan beberapa Host dan pilih satu layar setiap kali. Gateway memakai Blood untuk HTTP, daftar Host, signaling dan relay UDP. [Lapisan native Linux](native/tls.c) menghubungkan Blood ke OpenSSL dan fungsi sistem Linux. Gateway tidak memerlukan Node.js atau Tailscale.

## Dashboard Blood dan WebAssembly

[Dashboard](frontend/dashboard.blood) memakai `ui.App` untuk menggambar daftar Host, menangani input dan memvalidasi formulir. [Surface](frontend/surface.blood) menghubungkannya ke `ui.web`. Browser mengambil `surface.wasm`, adapter browser dari paket Blood dan daftar `/hosts.json` setelah login HTTPS. [Bridge](frontend/bridge.js) meneruskan tindakan dari Wasm ke endpoint yang sama. **Lihat layar** membuka viewer WebRTC bersama dari aplikasi Host.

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
file dist/linux-x86_64/gateway
```

Setiap perintah menghasilkan **satu biner**. Pilih sesuai arsitektur server tujuan yang ditampilkan oleh `uname -m`.

| Tujuan | Perintah | Hasil |
| --- | --- | --- |
| Linux x86_64 (Intel/AMD) | `./apps/gateway/build.sh --target linux-x86_64` | `dist/linux-x86_64/gateway` |
| Linux aarch64 (ARM64) | `./apps/gateway/build.sh --target linux-arm64` | `dist/linux-arm64/gateway` |
| Sama dengan mesin build | `./apps/gateway/build.sh` | `./gateway` |

### Build lintas arsitektur

Untuk membangun x86_64 dari Linux ARM64 pada Debian, sediakan paket `musl-dev:amd64` dan header UAPI dari `linux-libc-dev-amd64-cross`. Untuk arah sebaliknya gunakan `musl-dev:arm64` dan `linux-libc-dev-arm64-cross`. Jika memakai sysroot terpisah, atur `BLOOD_MUSL_SYSROOT` ke jalur absolut yang memuat header, berkas startup dan arsip musl serta header kernel untuk target tersebut. Skrip mendukung tata letak multiarch Debian dan sysroot dengan `usr/include` serta `usr/lib`.

[Build OpenSSL](build-openssl.sh) memakai sumber OpenSSL 3.5.10 yang sama dengan paket RTC dan memeriksa SHA-256 sebelum kompilasi. Jika arsip belum ada di `packages/rtc/.rtc-deps/src/`, skrip akan mengunduhnya. Hasil kompilasi disimpan per arsitektur di `.blood/gateway-musl/`. Bersihkan cache ini setelah mengganti toolchain atau memperbarui header musl.

Skrip membangun `gatewayweb` menjadi WebAssembly, lalu menanamkan Wasm, HTML, JavaScript, shader dan viewer WebRTC ke dalam biner. Jalankan ulang skrip setelah perubahan frontend, viewer atau pembaruan pustaka statis. Perintah `blood build gateway.main` saja melewatkan pengemasan dan pemilihan target musl.

## Memindahkan ke server

Salin hanya `gateway` sesuai arsitektur CPU server. Jika izin eksekusi hilang saat penyalinan, jalankan `chmod +x ./gateway`. Sebelum menyalin, Anda dapat memeriksa kedua berkas di mesin build.

```sh
file dist/linux-*/gateway
readelf -W -l -d -V dist/linux-x86_64/gateway
readelf -W -l -d -V dist/linux-arm64/gateway
```

Skrip build memeriksa arsitektur dan menolak berkas yang memiliki segmen `INTERP`, dependensi `NEEDED` atau referensi versi `GLIBC_`. Biner tetap memerlukan kernel Linux yang kompatibel.

Service menyajikan aset dari memori tanpa ekstraksi ke disk. Server tidak membutuhkan checkout repositori, direktori frontend, Blood, Node.js, perintah `openssl` atau desktop.

## Memasang sebagai service systemd

Hentikan gateway manual sebelum memasang service agar port bebas. Dari direktori privat tepercaya yang berisi biner dan data lama (jika ada), jalankan perintah berikut.

```sh
./gateway install
```

Installer tertanam memerlukan systemd aktif, shell Linux, utilitas GNU standar dan `useradd`. Pengguna biasa akan diminta autentikasi melalui `sudo`. Jika sudo tidak tersedia, jalankan sebagai root. Installer menyalin biner ke `/usr/local/bin/gateway`, memasang `/etc/systemd/system/gateway.service`, mengaktifkan autostart dan langsung menjalankan service sebagai pengguna sistem `rtc-gateway`. Jika proses gagal, systemd mencoba lagi setelah 10 detik.

Saat instalasi pertama, installer menyalin `gateway-cert.pem`, `gateway-key.pem`, `gateway-password` dan `gateway-hosts.json` yang tersedia di direktori kerja ke `/var/lib/rtc-gateway/`. Simpan salinan asal dengan aman. Gateway membuat pasangan TLS dan kata sandi jika belum tersedia. Jalankan perintah berikut untuk memeriksa status, URL HTTPS, sidik jari dan kata sandi bawaan untuk pengguna **gateway**.

```sh
systemctl status gateway.service
sudo journalctl -u gateway.service -n 30
sudo cat /var/lib/rtc-gateway/gateway-password
```

Untuk konfigurasi khusus, tulis satu `NAMA=nilai` per baris di `/etc/rtc-gateway.env` milik root dengan izin `0600`, lalu jalankan `sudo systemctl restart gateway.service`. Service tidak mewarisi variabel terminal. Gunakan jalur yang dapat dibaca akun service di luar direktori home. Service menyimpan data di `/var/lib/rtc-gateway/`.

Untuk memperbarui, jalankan `./gateway install` dari direktori unduhan versi baru. Perintah ini mengganti biner dan unit lalu memulai ulang service tanpa menyalin ulang data. Untuk menghentikan dan menonaktifkan autostart, jalankan `sudo systemctl disable --now gateway.service`.

## Menjalankan secara manual

Di server Linux dengan IPv4 LAN aktif, jalankan sebagai pengguna biasa dari direktori privat yang dapat ditulis. Gunakan direktori kerja yang sama setiap kali memulai service.

```sh
./gateway
```

Gateway memilih IPv4 privat pertama yang memenuhi syarat, membuka TCP dan UDP 8443, lalu menampilkan URL HTTPS beserta sidik jari SHA-256 sertifikat. Buka URL itu di browser. Nama pengguna adalah **gateway**. Baca kata sandinya di terminal lain pada server dengan `cat gateway-password` dari direktori yang sama.

| Berkas di direktori kerja | Kegunaan |
| --- | --- |
| `gateway-cert.pem` | Sertifikat TLS mandiri, berlaku 365 hari |
| `gateway-key.pem` | Kunci privat sertifikat |
| `gateway-password` | Kata sandi acak yang tetap berlaku setelah restart |
| `gateway-hosts.json` | Daftar Host, dibuat saat pertama kali diubah |

Ketiga berkas awal dibuat dengan izin `0600`. Simpan kunci privat dan kata sandi di server. Browser dapat menampilkan peringatan karena sertifikat ditandatangani sendiri. Cocokkan sidik jari sertifikat dengan yang tampil di terminal server sebelum memasukkan kata sandi. Untuk akses rutin dari internet, gunakan sertifikat yang dipercaya browser.

Gateway memakai kembali pasangan TLS yang ada. Jika hanya satu berkas tersisa atau pasangan tidak cocok, startup gagal tanpa menimpa berkas. Pulihkan pasangan dari cadangan. Untuk memperbarui sertifikat mandiri saat kedaluwarsa atau alamat berubah, hentikan gateway, pindahkan **kedua** berkas PEM ke direktori cadangan privat, lalu jalankan kembali dan periksa sidik jari baru.

### Pengaturan opsional

- `LAN_IP` memilih antarmuka jika server memiliki beberapa jaringan. `PORT` mengubah nomor port TCP dan UDP.
- `PUBLIC_IP` dan nama DNS dari `ORIGIN` ikut dimasukkan ke sertifikat mandiri jika sudah ditentukan saat pembuatannya.
- `CERT` dan `KEY` harus ditentukan bersama. Gateway memuat sertifikat dan kunci dari jalur tersebut. Jika keduanya belum ada, gateway membuat pasangan mandiri di sana. Direktori induk harus tersedia.
- `PASSWORD` menggantikan kata sandi berkas. Gunakan minimal 24 karakter ASCII tanpa spasi. Tanpa pengaturan ini, gateway memakai `gateway-password`.
- `HOSTS_FILE` menentukan lokasi daftar Host. Arahkan ke berkas JSON lama jika perlu mempertahankan data instalasi sebelumnya.

Contoh ini memakai nama DNS dan pasangan TLS yang sudah tersedia.

```sh
LAN_IP=192.168.1.10 ORIGIN=https://layar.example.org:8443 \
CERT=/etc/gateway/fullchain.pem KEY=/etc/gateway/key.pem ./gateway
```

## Membuka layar

1. Aktifkan **Remote** di Mac. Pastikan Linux bisa mencapai Mac pada TCP 7445 dan UDP dinamis untuk WebRTC. Gunakan LAN tepercaya karena signaling antara gateway dan Mac memakai HTTP.
2. Buka dashboard dan isi nama tampilan serta IPv4 privat Mac. Klik **Daftarkan**. IP yang sama memperbarui nama. **Hapus** juga memutus sesi Host tersebut.
3. Klik **Lihat layar**. Di Mac, setujui **View only** atau **Allow control** dalam 45 detik. Mac melihat IP gateway sehingga pemilik Mac perlu memastikan siapa yang meminta akses. Setelah disetujui, video otomatis tampil. Klik **Putuskan** lalu gunakan tombol kembali browser untuk memilih Host lain. Jika browser hilang, relay dilepas setelah 30 detik tanpa paket browser.

## Akses dari luar

Tambahkan `export PUBLIC_IP=203.0.113.10` sebelum menjalankan program. Ganti dengan IPv4 publik router. Arahkan DNS publik ke IP tersebut dan gunakan DNS lokal untuk mengarahkan nama yang sama ke LAN_IP. Jika IP publik berubah, perbarui DNS dan PUBLIC_IP lalu mulai ulang gateway.

Teruskan **TCP 8443** (HTTPS) dan **UDP 8443** (WebRTC) ke 192.168.1.10 dengan nomor port yang sama. Sesuaikan keduanya jika PORT berubah. Batasi sumber di firewall bila memungkinkan. Biarkan TCP 7445 dan port Mac hanya di LAN. Semua pemegang kata sandi bisa mengelola daftar dan meminta akses. Gunakan jendela privat dan tutup setelah selesai untuk menghapus login HTTP Basic.

Gateway mengganti kandidat ICE Host dengan IP gateway untuk klien LAN atau IP publik untuk klien luar. Video, audio dan input lewat relay UDP yang sama. Browser harus memakai IPv4 sumber yang sama untuk HTTPS dan UDP. Proxy HTTP, jaringan yang memblokir UDP, atau CGNAT tanpa penerusan port dari ISP dapat menghalangi sesi. Tidak ada fallback TURN.

## Pengujian

Jalankan `blood check` dan `blood test -k gateway` untuk menguji nama sertifikat, persistensi kata sandi, batas subnet, penyimpanan, format HTTP, aset Wasm, tampilan desktop dan ponsel, penyesuaian SDP serta pemilihan alamat UDP. Untuk uji router, gunakan browser dari jaringan seluler, setujui sesi di Mac dan periksa gambar bergerak serta input jika diizinkan.
