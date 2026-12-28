# Uji akhir 0028 di macOS

**AC-1 sampai AC-4 lulus.** Sol menjalankan tes pada pohon indeks `6497f2a6f7a3afc88151c90a6b67586ae7d2bb89` yang sama dengan [ulasan](review-report.md), sebelum dan sesudah pengujian. Lingkungan memakai macOS 27.3.1 arm64, Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4.

| Perintah | Hasil | Exit |
|---|---|---|
| `git diff --cached --check` | Bersih | 0 |
| `blood check` | Workspace valid | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 142 lulus, 0 gagal, 0 dilewati | 0 |
| `scripts/package-test.sh` | Paket mandiri lulus 142 tes. Klien eksternal lulus | 0 |
| `node scripts/browser-ipv4.mjs --host --release` | Kedua skenario lulus. Kanal input menerima pong:17, kanal lain ditolak dan port dapat dipakai kembali | 0 |
| `node scripts/browser-ipv4.mjs` | 38 lulus, mencakup 17 loopback, 13 wire, 7 LAN dan 1 delayed consent | 0 |

Tiga tes Receiver mencakup pilihan H.264 dan data, transaksi dan isi jawaban yang tertukar, sesi lama, replay, 22 mutasi dan hilangnya bagian aplikasi. Jawaban yang benar tetap bisa dipakai sesudah penolakan. Chromium menguji pengirim lama. Bukti Receiver terbatas pada negosiasi lokal.
