# Verifikasi 0027 pada macOS

Astra menulis perubahan berdasarkan Plan 07 dan pemeriksaan arsitektur oleh subagen Astra. Subagen Developer Sol memeriksa implementasi. Semua perubahan disatukan untuk satu commit setelah gate dan graf sesuai instruksi pengguna. Basis `4e3d0c0`, pohon Git implementasi `629c01640b0beb4ac3e1646bb70dfbd8c2998964`. macOS 27.3.1 arm64, Blood 0.0.23 dan Chromium 161.0.8219.4.

| AC | Pemeriksaan | Hasil |
|---|---|---|
| 1 | `blood check`, `blood test`, perbandingan blob | Lulus sebelum dan sesudah, 139 tes. Ulang tanpa cache verdict lulus. Semua 37 berkas Blood lama, tiga sumber native, dua tes C dan lisensi identik. |
| 2 | Ekspor indeks bersih, `./scripts/prepare-rtc.sh`, mode `--browser`, `node scripts/browser-ipv4.mjs --host` | Ketiga arsip lolos SHA-256 tanpa cache paket. CMake native 4.5.1 tersedia langsung di PATH melalui salinan distribusi lokal. Dua frame AB, pong:17 dan port bebas. Ulang release dua kali lulus. |
| 2 | Lima masukan rusak dan satu tawaran sah tanpa koneksi peer | Exit 1 sesuai harapan tanpa membocorkan SDP. Port bebas setelah kegagalan. |
| 3 | `scripts/package-test.sh` | RTC mandiri lulus check dan 139 tes. Aplikasi terpisah membuat sesi, memeriksa port dan menutup sesi di workspace sementara. |
| 4 | `scripts/session-test.sh`, `scripts/video-test.sh`, `node scripts/browser-ipv4.mjs` | Sebelum dan sesudah lulus 15, 25 dan 38 skenario yang sama. |
| 4 | `node --test scripts/*.test.mjs` dan fungsi build pada scripts/measure-build.mjs | 22 tes lulus. Driver release berhasil dibangun dari 4e3d0c0 dan pohon implementasi dengan dependensi yang sama. |

Seluruh perintah positif keluar 0. Cache Blood pengguna tetap tersedia. Pengujian bersih mengisolasi sumber serta dependensi native dan alat browser. Python masih dipakai pada penyiapan alat regresi. Tidak ada pengukuran kinerja baru.

## Setelah ulasan pertama

[BUG-001](bugs/BUG-001.md) mencatat reproduksi, diagnosis dan uji regresi. Kedua tes C terpisah untuk transport dan SCTP juga lulus. Pada skenario penolakan, pesan `Host session failed` dan exit 1 diharapkan dari proses anak. Driver mengharuskan penanda penolakan, nihil balasan dan port bebas.
