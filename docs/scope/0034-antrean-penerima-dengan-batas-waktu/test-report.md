# Tes akhir 0034 pada macOS arm64

Subagen Sol (gpt-6.2-sol medium) memeriksa pohon indeks `2691b0adfe4de85567478891fc212c9f6f18abe8` terhadap `9f2137c`. Hanya laporan ulasan yang berubah sesudah peninjauan. Semua perintah berikut lulus pada percobaan pertama dengan kode 0.

| Perintah | Hasil |
| --- | --- |
| `blood check` | Workspace valid |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 192/192 dijalankan, tanpa tes dilewati. AC-1 sampai AC-3 mencakup byte SRTP, putaran, urutan, tenggat, batas, alasan dan kepemilikan. |
| `tests/e2e/input-macos.sh` | Pilihan 17 dan 42 pada jalur IPv4 dengan IDR dan P |
| `tests/e2e/viewer-macos.sh` | VideoToolbox, Metal, input, buka ulang dan penolakan kasus negatif |
| `tests/e2e/desktop-macos.sh` | AC-4 lulus pada delapan sesi dan 16 pemakaian ulang port UDP |
| `scripts/receiver-test.sh` | Dua proses Blood, SRTP dan RR |
| `scripts/session-test.sh` | 19/19 |
| `scripts/video-test.sh` | 27/27 |
| `scripts/video-test.sh --main10` | 28/28 |
| `scripts/package-test.sh` | 184/184 dan klien eksternal |
| `node scripts/browser-ipv4.mjs --host --release` | Chromium 161.0.8219.4, 2/2, run 791b6e5f-41f6-458d-ada8-a6c0c32e19b9 |
| `node scripts/browser-ipv4.mjs` | Chromium IPv4, 38/38, run c3fe1428-fbaa-4aaf-b2a3-c510fa9204a7 |

AC-4 membandingkan pilihan 17 pada sesi biasa dan saat pengambilan ditahan. Konfirmasi tiba selama 709 ms penahanan. Tiga penggantian mengubah waktu RTP dari 117000 menjadi 144000. Pengambilan pertama cocok dengan waktu terbaru dan Metal memeriksa gambar 120 × 80 untuk 17. Pilihan 42 juga tampil pada skenario gambar terlambat. Regresi pengirim AC-5 lulus.

Untuk memeriksa catatan ringan peninjau, Tester menambah satu tes di salinan sementara paket. Sesudah mengambil paket 1, masukkan paket 4 sampai 7 dengan marker dan waktu berbeda. Paket 3 tanpa marker membawa waktu kelima. Receiver menghitung lima gambar terbuang karena kapasitas, tanpa hitungan terputus, lalu menerbitkan paket 8 dengan waktu 8. Dua pengujian salinan lulus 185/185. Kasus tambahan ini hanya dijalankan di salinan sementara.
