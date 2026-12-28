# Verifikasi 0035 pada macOS 27.3.1 arm64

Astra memimpin dari main di `be7a88a`. Subagen Astra (gpt-6.3-astra xhigh) memeriksa arsitektur. Sol memeriksa silang [kontrak](../../specs/0035-laporan-rtcp-dan-pemulihan-gambar.md). Sol (gpt-6.2-sol high) menulis kode dan tes sebagai tugas terkoordinasi. Metadata Codex mengonfirmasi model. Pengguna meminta satu commit setelah seluruh pemeriksaan dan pembaruan graf.

## Verifikasi pohon b1af90d25a8cc01fea48644752de659b6b030a87

Blood 0.0.23 pada macOS. Rangkaian berikut dijalankan berurutan dengan kode keluar 0.

| Kriteria | Perintah | Hasil |
| --- | --- | --- |
| AC-1 sampai AC-3 | `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` | 198/198. Enam tes 0035 memeriksa paket terlindungi, interval, sumber, replay, pembatasan PLI, antrean dan pengukuran RTT. |
| AC-1 | `scripts/receiver-test.sh` | Dua proses Blood tersambung sekali. Satu paket SRTP PT 96 diterima, satu RR produksi dikirim dan diterima. |
| AC-4 | `tests/e2e/viewer-macos.sh` | Host mencatat satu PLI dan RequestKeyframe sebelum IDR 96000. Viewer menerima balasan 42, satu gambar rusak dan IDR 96000. Metal memeriksa gambar awal 96 × 64 dan pilihan 42 pada 120 × 80 dalam sesi yang sama. Kasus negatif lulus. |
| AC-5 | `tests/e2e/input-macos.sh` dan `tests/e2e/desktop-macos.sh` | IDR dan P cocok untuk 17 dan 42. Sesudah jeda 708 ms Viewer mengambil RTP 144000 yang terbaru. Penolakan kasus negatif dan penggunaan ulang port lulus. |
| AC-5 | `scripts/session-test.sh`, `scripts/video-test.sh`, `scripts/video-test.sh --main10`, `scripts/package-test.sh` | 19/19, 28/28, 29/29 (Y=513), 190/190 dan konsumen eksternal. |

## Angka acuan

Pada masukan waktu terkendali, nomor 65534 lalu 1 menghasilkan urutan tertinggi 65537, kehilangan dua paket, fraksi interval 170 dan jitter 50. Setelah dua paket terlambat, total hilang kembali nol. Sebelum SR, LSR dan DLSR nol. Pada jeda 625 ms, pengirim membaca LSR 0xba987654 dan DLSR 40960. Tes RTT memakai selisih jam buatan satu detik untuk memeriksa penerimaan sampel.

Saat pengembangan, tes ICE 0004 AC-1 pernah gagal di ice_tests.blood baris 451 ketika dua build lain berjalan. Penyebab belum dipastikan. Tes sendiri dan rangkaian penuh tanpa perubahan kode lulus.

AC-5 Chromium 161.0.8219.4 lulus dengan kode 0. `node scripts/browser-ipv4.mjs --host --release` 2/2 pada run `59687a60-a071-4b97-b337-63faeab876ef`. `node scripts/browser-ipv4.mjs` 38/38 pada run `0b9f18c4-6dc5-4820-8205-8fa5e62f3188`.

## Verifikasi perbaikan R1 dan R2

Subagen Sol baru mereproduksi R1 sebelum memperbaikinya. Pada pohon `b51b53abd0fb2764899dade6ecf35abf817ef0a7` Viewer tetap memproses SR dalam paket gabungan dan mengabaikan PLI untuk SSRC pelapornya. Provider terisolasi menunda kiriman UDP. Acuan dan tenggat tetap, lalu poll tanpa RTP baru mengirim satu RR dengan kehilangan 128/256 dan satu PLI. Kesalahan tetap menghasilkan satu Disconnected dengan alasan Io atau Protection. Port bisa dipakai kembali.

Verifikasi ulang kode keluar 0 untuk blood check, blood test tanpa cache 199/199, Viewer dengan pemulihan, dua proses Receiver, sesi 21/21 dan video 28/28. Rangkaian lengkap dijalankan lagi sesudah ulasan.
