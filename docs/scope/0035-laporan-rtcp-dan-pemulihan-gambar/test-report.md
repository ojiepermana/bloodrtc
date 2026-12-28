# Tes akhir 0035 pada macOS arm64

Subagen Sol (gpt-6.2-sol medium) menjalankan 12 perintah berurutan pada macOS 27.3.1 dan Blood 0.0.23. Pohon `2c21e78ef943c6d7e2c445cc4bbd8c79b60bbae0` hanya berbeda dari hasil [ulasan](review-report.md) pada laporan dan centang ulasan. Seluruhnya lulus dengan kode keluar 0 tanpa pengulangan. Tidak ada perubahan selama pengujian.

| Perintah | Bukti |
| --- | --- |
| `blood check` | Workspace valid |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 199/199 tanpa tes dilewati. Tujuh tes 0035 mencakup AC-1 sampai AC-3 termasuk RR pada dua interval, SR, replay, arah PLI dan pemulihan |
| `tests/e2e/input-macos.sh` | Pilihan 17 dan 42, byte IDR dan P sesuai |
| `tests/e2e/viewer-macos.sh` | AC-4. Host mencatat satu PLI dan RequestKeyframe sebelum IDR 96000. Viewer mencatat satu gambar rusak, IDR 96000 dan balasan 42. Metal memeriksa piksel pilihan 42 pada 120 × 80 dalam satu koneksi |
| `tests/e2e/desktop-macos.sh` | Jeda 705 ms dan tiga penggantian. RTP pertama setelah jeda 144000 sesuai gambar terbaru. Kasus negatif dan 16 penggunaan ulang port lulus |
| `scripts/receiver-test.sh` | Satu koneksi per proses, satu paket SRTP PT 96, satu RR produksi diterima lewat SRTCP |
| `scripts/session-test.sh` | 21/21 termasuk UDP tertunda, percobaan ulang tanpa RTP baru, kesalahan I/O dan proteksi |
| `scripts/video-test.sh` | 28/28 |
| `scripts/video-test.sh --main10` | 29/29, Y=513 |
| `scripts/package-test.sh` | 191/191 dan konsumen eksternal |
| `node scripts/browser-ipv4.mjs --host --release` | 2/2 pada Chromium 161.0.8219.4, run `cb84f030-45b5-4f64-9a8f-d95c88cd14aa` |
| `node scripts/browser-ipv4.mjs` | 38/38 pada Chromium yang sama, run `b86e8b56-e94f-431e-9d96-4b4c916feb27` |

Regresi AC-5 lulus. Kegagalan sesekali pada 0004 AC-1 saat pengembangan tidak terulang.
