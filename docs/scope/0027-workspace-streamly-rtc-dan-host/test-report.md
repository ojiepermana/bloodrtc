# Uji akhir 0027 di macOS

**Lulus AC-1 sampai AC-4.** Subagen Tester menjalankan pengujian pada cabang `main`, basis `4e3d0c0f1c7776aee15e047375f36c5a61fdf41c`. Pohon indeks `c03591c414b0772733b59a204ee3e082fe1ae788` cocok dengan [ulasan independen](review-report.md). Lingkungan uji memakai macOS 27.3.1 arm64, Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4.

| AC | Perintah | Hasil yang diperiksa | Exit |
|---|---|---|---|
| 1 | `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` | Workspace valid. Seluruh 139 tes lulus, 0 gagal, 0 dilewati. | 0, 0 |
| 1, 3 | `scripts/package-test.sh` | Salinan RTC tanpa workspace induk lulus check dan 139 dari 139 tes. Konsumen eksternal dengan izin FFI membuat sesi, memeriksa port dan menutup sesi dengan sukses. | 0 |
| 2 | `node scripts/browser-ipv4.mjs --host --release` | Kedua skenario lulus. Pada loopback IPv4, Chromium mendekode dua gambar, piksel merah lalu biru (`AB`), dan menerima `pong:17` pada `input`. Host menolak `control` tanpa membalas. Driver berhasil mengikat ulang port pada kedua sesi. | 0 |
| 4 | `scripts/session-test.sh` dan `scripts/video-test.sh` | Lulus 15 dari 15 skenario sesi dan 25 dari 25 video. | 0, 0 |
| 4 | `node scripts/browser-ipv4.mjs` | Lulus 38 skenario pengirim, termasuk loopback, LAN, pencabutan dan kedaluwarsa persetujuan. | 0 |
| 4 | `node --test scripts/*.test.mjs` | Lulus 22 dari 22 tes, 0 gagal, 0 dilewati. | 0 |
| 4 | `build(dir, sha)` dari `scripts/measure-build.mjs`, lewat `node --input-type=module` | Build release menghasilkan berkas yang dapat dieksekusi untuk kedua SHA di atas. Setiap build memakai direktori sementara absolut yang kosong, driver dan dependensi native yang sama. | 0 |
| 1, 4 | `git diff --cached --check` dan `git diff --exit-code` | Pemeriksaan spasi lulus. Seluruh 42 perpindahan tercatat identik dengan `-M100%`. Bukti scope 0024 sampai 0026 tetap utuh. | 0, 0 |

Pesan `Host session failed` datang dari proses anak pada skenario penolakan kanal [BUG-001](bugs/BUG-001.md). Driver memeriksa kegagalan tersebut dan keluar sukses.

## Batas bukti

Hasil pengirim sebelum migrasi, penyiapan dari cache paket kosong, build Host dari ekspor bersih, lima masukan rusak dan batas waktu tanpa peer mengacu pada [verifikasi pengembangan](development-report.md). Uji akhir memakai dependensi lokal yang sudah disiapkan. Blood memakai penyimpanan pengguna. Cakupan terbatas pada macOS dan build pengukuran tanpa benchmark baru.
