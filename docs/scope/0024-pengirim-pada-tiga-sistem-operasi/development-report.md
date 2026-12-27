# Pengujian awal pengirim pada tiga sistem operasi

**Blocked pada tahap pengembangan.** [Scope 0024](../0024-pengirim-pada-tiga-sistem-operasi.md) mensyaratkan [bukti eksekusi di tiga sistem](../../specs/0024-pengirim-pada-tiga-sistem-operasi.md). Windows belum tersedia. Hasil di bawah berasal dari `main` pada `76d91a8bb530ae8392cc1d912851cb1f758e9747`. Rancangan sudah dicentang. Ulasan independen dan pengujian akhir belum dimulai.

## Lingkungan dan cara mengulang

Kedua pengirim memakai Apple M4 Pro, Blood 0.0.23, OpenSSL 3.5.10 untuk DTLS, libSRTP 2.8.3 dan usrsctp 0.9.5.0 dari [skrip penyiapan](../../../scripts/prepare-rtc.sh). Pengujian Blood memakai mode uji dengan peer lokal dan gangguan terkontrol. Pengujian Chromium menjalankan [probe](../../../probe.blood) dengan `--release` dan gambar sintetis. Tiap baris menyimpan ringkasan bukti lokal tanpa SDP, isi pesan pengguna atau alamat LAN.

### macOS 27.3.1, build 26C91

Darwin 27.3.0 arm64, Blood `d1b78d0b`, Apple Clang 21.0.0, Node.js 26.15.1 dan Chromium 161.0.8219.4. LAN menggunakan alamat antarmuka pada komputer yang sama.

| run_id | Perintah | Keluar | Pengamatan |
| --- | --- | --- | --- |
| rtc24-mac-76d91a8 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `sh scripts/session-test.sh`, `sh scripts/video-test.sh` | 0 masing masing | Pemeriksaan berhasil. 139/139, 14/14 dan 23/23 lulus. |
| ec9e5dd2-1d43-4b63-a145-7c7c8167f65e | `node scripts/browser-ipv4.mjs --dual --release` | 0 | Empat jalur IPv4 dan IPv6 pada loopback dan LAN. Setiap sesi mendekode dua gambar AB, menerima satu input dan melepas port. |
| c717e9cd-b679-4c6f-b9a9-8bec28e62cab | `node scripts/browser-ipv4.mjs --migration --release` | 0 | Kedua arah migrasi loopback mempertahankan urutan RTP, empat paket sebelum dan empat sesudah perpindahan. |
| 92386a40-5fec-40a2-972f-9a9366a5424d | `node scripts/browser-ipv4.mjs --release` | 0 | 38 skenario IPv4 lulus. Pada kedua peran DTLS, bundle menghasilkan dua gambar dan 50 paket Opus. Penutupan dari callback melepas port. Pada kedaluwarsa izin, peer mencatat nol paket terlambat. |

### Linux dalam Kiri

Debian 12 aarch64, kernel 6.18.58, Blood `2104e071`, Node.js 26.10.0. Kontainer `node:26.10.0-bookworm-slim` menggunakan salinan sumber dari Git dan hasil build lokal `JOBS=8 sh scripts/prepare-rtc.sh`. IPv6 tersedia pada loopback saja. Percobaan pertama `blood test` keluar 2 karena Clang belum terpasang. Seluruh 139 tes ditolak sebelum eksekusi.

Pengulangan memakai Clang dan LLD 19.1.7, Chromium Debian 156.0.8078.159, FFmpeg sistem dan Playwright 1.66.1. Playwright menjalankan Chromium sistem melalui symlink pada jalur executable di kontainer.

| run_id | Perintah | Keluar | Pengamatan |
| --- | --- | --- | --- |
| rtc24-linux-76d91a8 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `sh scripts/session-test.sh`, `sh scripts/video-test.sh` | 0 masing masing | Pemeriksaan berhasil. 139/139, 14/14 dan 23/23 lulus. |
| cfd4f4f6-3126-4098-9c73-4873876366a9 | `node scripts/browser-ipv4.mjs --migration --release` | 0 | Dua arah migrasi loopback lulus dengan dua gambar, dua input, urutan RTP kontinu dan port bebas per sesi. |
| d08cb585-a33a-4ef0-8497-bb2b907b5acf | `node scripts/browser-ipv4.mjs --release` | 0 | 38 skenario IPv4 lulus di loopback dan jaringan kontainer. Kedua peran DTLS dengan bundle menerima dua gambar dan 50 paket Opus. Saat izin kedaluwarsa, tidak ada paket terlambat. |

### Windows

**Blocked.** Tidak ada host Windows, VM Windows atau workflow GitHub Actions yang tersedia untuk menjalankan pengirim. Pemeriksaan repositori juga tidak menemukan runner terdaftar. Belum ada hasil build, versi penyedia, informasi jaringan atau sesi Windows. [Paket Blood](../../../package.blood#L8) menghubungkan [transport](../../../native/transport.c#L5) dan [SCTP](../../../native/sctp.c#L5) yang menyertakan header POSIX tanpa syarat. Transport menggunakan `pipe` dan `poll` pada baris 267 dan 282. Kode Windows dari proyek acuan di `tailrtc/` berada di luar daftar sumber FFI. Temuan ini berasal dari inspeksi subagent Developer dan pemeriksaan ulang oleh Leader.

## Sisa bukti sebelum verifikasi

* **AC-1 dan AC-4.** Mulai lagi dengan satu sesi nyata di Windows. Di setiap OS, buktikan perubahan batas laju saat sesi aktif, pemeriksaan nada di peer, lalu koneksi sesi kedua dalam proses yang sama setelah tutup normal, dari callback dan setelah gagal. Probe saat ini mengatur batas sebelum terhubung dan mengirim paket Opus hening. Bind ulang port oleh Node hanya menguji pelepasan port. Catat jumlah pegangan sebelum dan sesudah siklus.
* **AC-2 dan AC-3.** Lengkapi setiap kombinasi peran DTLS dan H.264, H.265 serta Main10 dengan peer terkontrol. Pisahkan hasil browser dari kemampuan pengirim. Lengkapi skenario IPv4 saja, penyaringan Tailscale, gangguan soket per OS dan penangguhan 31 detik dengan kiriman tertunda. Pengujian timer biasa belum mencakup keadaan saat jam media berhenti selama tidur.
* **AC-5.** Lengkapi catatan Windows dan uji penolakan bukti yang tidak menyertakan versi penyedia atau hanya mencatat kompilasi. Sampai seluruh kriteria terpenuhi, tahap pengembangan tetap terbuka.
