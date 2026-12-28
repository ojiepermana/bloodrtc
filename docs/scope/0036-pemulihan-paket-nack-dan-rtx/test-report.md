# Tes akhir 0036 pada macOS

Subagen penguji menjalankan 14 perintah berurutan dari akar repositori pada 28 Desember 2026. Semuanya lulus sekali jalan dengan kode keluar 0. Tidak ada kasus gagal atau dilewati. Kasus negatif yang mengharapkan penolakan sesi lulus.

## Revisi dan lingkungan

Cabang `main` memiliki basis bersama dengan `origin/main` di `9cd313714040d887e9c6fc5171a80243abc169ed`. Indeks berisi 22 berkas untuk pohon `f2abb458c4dfe6a64a99a40ffa72cbacce3dcdf3`. Dibandingkan dengan pohon [ulasan independen](review-report.md) `5211491ba746b61b2a606ceb0bd930f64adc3980`, hanya laporan ulasan dan centang ulasan yang berubah. Indeks tetap sama hingga tes selesai. Saat diperiksa sebelum dan sesudah tes, tidak ada perubahan di luar indeks atau berkas baru yang belum dilacak.

Lingkungan uji memakai macOS 27.3.1 arm64, Blood 0.0.23, Node.js v26.15.1, Chromium 161.0.8219.4 dan Apple Clang 21.0.0. Skrip `sh /tmp/rtc36.vaL08u/final/verify.sh` keluar 0. Variabel `T` menunjuk direktori sementara skrip. Setiap langkah menyimpan keluaran di `$T/step` diikuti ID langkah.

## Hasil per perintah

| ID | Perintah | Kode keluar | Hasil |
| --- | --- | --- | --- |
| 0 | `blood check` | 0 | Pemeriksaan workspace lulus. Blood memakai penyimpanan bawaan di cache pengguna dan mengabaikan direktori `.blood` lokal. |
| 1 | `env BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 207/207 lulus tanpa cache hasil, termasuk 10 tes bertanda 0036. |
| 2 | `tests/e2e/input-macos.sh` | 0 | Host dan Viewer mencocokkan pilihan 17 dan 42 serta gambar IDR dan P. |
| 2a | `tests/e2e/viewer-macos.sh` | 0 | Host menerima satu PLI sebelum IDR 96000. Viewer pulih dalam satu koneksi dan Metal memverifikasi piksel pilihan 42. |
| 2b | `tests/e2e/desktop-macos.sh` | 0 | Dekoder melanjutkan setelah 706 ms dan tiga penggantian. RTP pertama sesuai gambar terbaru pada 144000. Kasus negatif dan 16 pemakaian ulang port lulus. |
| 3 | `scripts/receiver-test.sh` | 0 | Dua proses Blood pada IPv4 masing masing tersambung sekali. Penerima menerima satu paket PT 96 dan pengirim menerima satu RR melalui SRTCP. |
| 4 | `scripts/session-test.sh` | 0 | 22/22 lulus termasuk percobaan ulang NACK saat UDP tertunda. |
| 5 | `scripts/video-test.sh` | 0 | 28/28 lulus. |
| 5a | `scripts/video-test.sh --main10` | 0 | 29/29 lulus termasuk Main 10, PT 110, 128 × 96 dan Y=513. |
| 6 | `scripts/package-test.sh` | 0 | 199/199 lulus dan konsumen eksternal berhasil dijalankan. |
| 7 | `node scripts/browser-ipv4.mjs --host --release` | 0 | 2/2 lulus termasuk balasan 17 dan penolakan kanal yang salah. ID `be4fc09f-f82a-4d36-ac16-657849d7f375`. |
| 8 | `node scripts/browser-ipv4.mjs` | 0 | 38/38 lulus termasuk pencabutan dan kedaluwarsa persetujuan. ID `b9c9d763-41fc-4a1b-afd3-f45cebee1048`. |
| 9 | `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/transport_test.c -Lpackages/rtc/.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o "$T/transport_test"` | 0 | Uji transport C berhasil dikompilasi dengan peringatan sebagai galat. |
| 10 | `"$T/transport_test"` | 0 | 5/5 kelompok lulus mencakup SRTP, SRTCP, putaran nomor, 16 sumber, kesalahan sertifikat dan profil, kegagalan pembuatan konteks serta pemulihan DTLS. |

## Kriteria penerimaan

* **AC-1 lulus.** `receiver_tests.blood` menerima H.264 PT 96, NACK, PLI dan RTX PT 97 dengan `apt=96`. Pemetaan parsial, FID terbalik, SSRC nol atau sama ditolak tanpa mengubah sesi. Jawaban 0035 tetap mengaktifkan PLI.
* **AC-2 lulus.** Pada loopback IPv4, `receiver_video_tests.blood` menahan fragmen terenkripsi nomor 0 di antara 65535 dan 1. Pengirim menerima satu NACK dan mengirim satu RTX dari riwayat. Tes mencocokkan PT 96 dan 97, kedua SSRC, nomor luar 65535, nomor asli 0 dan waktu RTP 90000. Kedua urutan kedatangan menghasilkan satu gambar yang identik sampai ke byte sebelum 500 ms. Kehilangan awal 1 dan sisa 0. Hitungan pemulihan bernilai 1 bila RTX tiba lebih dulu dan 0 bila paket asli mendahului RTX.
* **AC-3 lulus.** `receiver_feedback_tests.blood` memeriksa 18 celah dalam dua pasangan PID dan BLP serta pembatasan umpan balik menurut peran. RR tetap menghitung RTP asli. Urutan RTX 103, asli 103 lalu RTX 102 menghasilkan dua gambar tepat sekali dan dua pemulihan. Antrean penuh tetap utuh saat menolak RTX. Tes mencakup duplikat, replay, kegagalan autentikasi serta kesalahan sumber, PT, waktu, marker dan nomor asli.
* **AC-4 lulus.** Tanpa RTX, penerima mengirim satu PLI dan nol NACK. Riwayat kosong memicu permintaan keyframe. Setelah usia gambar disimulasikan mencapai 500 ms, perbaikan terlambat ditolak, kehilangan awal dan sisa masing masing 1 dan IDR berikutnya diterima pada sesi yang sama. Langkah 4 membuktikan satu percobaan ulang NACK tanpa memperpanjang tenggat.
* **AC-5 lulus.** Seluruh rangkaian di atas memenuhi regresi macOS termasuk pengirim Host dan Chromium IPv4. Bukti pemulihan RTX berasal dari pengujian kehilangan terkontrol pada loopback di satu Mac. Uji desktop memeriksa tampilan dan alur input. Pengukuran 1080p60 termasuk lingkup 0038.
