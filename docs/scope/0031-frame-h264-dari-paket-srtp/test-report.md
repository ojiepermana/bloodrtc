# Uji akhir 0031 pada macOS

**Lulus.** Kelima kriteria [spesifikasi 0031](../../specs/0031-frame-h264-dari-paket-srtp.md) terpenuhi pada macOS 27.3.1 (26C91), arm64, Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4. Penguji menjalankan perintah secara berurutan dari akar workspace pada cabang `main` setelah [ulasan kedua](review-report.md).

## Revisi

`git write-tree` sebelum dan sesudah pengujian menghasilkan `3245d733c81b8cea031ad75e5ce767494793ca74`, sama dengan indeks yang diulas. Basis `HEAD` adalah `a6237d2dbbf554230f352468f6e4e7d18bbe6c9a`. Terhadap basis ini ada 20 berkas dalam indeks, terdiri dari dua berkas di akar, lima di aplikasi, enam di docs, lima di RTC dan dua skrip. `git diff --name-only` kosong. Sebelum penulisan laporan ini, `git ls-files --others --exclude-standard` hanya mencatat `review-report.md` di direktori scope.

## Hasil perintah

| Perintah | Kode keluar | Harapan | Hasil |
| --- | --- | --- | --- |
| `git diff --cached --check` | 0 | Diff bersih | Tanpa diagnostik. |
| `blood check` | 0 | Workspace valid | `ok: check`. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | Semua tes workspace lulus | 173/173 termasuk 14 tes 0031. |
| `tests/e2e/input-macos.sh` | 0 | Dua sesi IPv4 dengan pilihan berbeda | Host menerapkan 17 dan 42. Viewer mengonfirmasi kedua nomor dan mencocokkan IDR serta P pada setiap sesi. |
| `scripts/receiver-test.sh` | 0 | Dua proses Blood bertukar media dan laporan | Satu Connected per sisi, satu SRTP PT 96 diterima dan satu SRTCP RR sampai ke pengirim. |
| `scripts/session-test.sh` | 0 | Regresi sesi lulus | 19/19 lulus. |
| `scripts/video-test.sh` | 0 | Regresi video lulus | 27/27 lulus. |
| `scripts/video-test.sh --main10` | 0 | Video Main 10 sesuai acuan | 28/28 lulus, PT 110, yuv420p10le, 128×96, Y 513. |
| `scripts/package-test.sh` | 0 | Paket dan klien eksternal berfungsi | 169/169 lulus dan `PASS external client`. |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | Host membalas input dan menolak kanal lain | 2/2 lulus, piksel AB, `pong:17`, kanal control ditolak tanpa balasan dan kedua port dapat dipakai lagi. ID `29805182-d28e-4323-8ed6-11af282dec2f`. |
| `node scripts/browser-ipv4.mjs` | 0 | Regresi browser pengirim lulus | 38/38 lulus termasuk loopback, LAN, pencabutan dan kedaluwarsa persetujuan. ID `525d5259-d1ab-4509-bddf-68cb09db5f6b`. |

## Bukti per kriteria

* **AC-1.** Hanya media sah boleh masuk ke perakit. Tes menolak sumber lain, SSRC audio, PT salah, tag rusak dan pengulangan paket. Padding sah dibuang. Padding rusak yang terautentikasi menggugurkan gambar beserta ekornya.
* **AC-2.** Byte dan metadata harus cocok dengan acuan. Pengirim lama menghasilkan dua paket untuk SPS dan PPS dalam STAP-A serta IDR tunggal, lalu tiga paket FU-A untuk gambar P. Kedua hasil Annex B cocok hingga byte terakhir. Penanda keyframe hanya aktif pada IDR. Waktu RTP berputar dari 4294967295 ke 0.
* **AC-3.** Hanya gambar lengkap terbaru boleh diambil sekali. Celah, paket terlambat, duplikat, pergantian waktu dan fragmen cacat tidak menghasilkan gambar parsial. Tes menerima tepat 2048 paket dan 4 MiB, menolak satu paket atau satu byte berlebih dan memeriksa pemulihan. Tenggat rakitan serta hasil lengkap berlaku terpisah selama 500 ms. Saat izin habis sebelum pengambilan, kedua buffer kosong dan satu peristiwa putus diterima. Setelah penutupan, data yang sudah diambil tetap dapat dibaca.
* **AC-4.** Hanya SDP boleh melewati berkas. Direktori setiap sesi memuat tepat `offer`, `request` dan `answer`. Viewer menolak 256 sebelum tawaran. Untuk 17 dan 42, Viewer menerima IDR pada 90000, mengirim pilihan, lalu memeriksa balasan dan gambar P pada 93000 dalam sesi yang sama. Tes Viewer juga menolak pilihan, byte, waktu dan penanda keyframe yang keliru.
* **AC-5.** Semua perintah selesai dengan kode 0. Tidak ada tes gagal, dilewati atau ditolak. Blood memperingatkan bahwa penyimpanan workspace memakai cache pengguna dan mengabaikan direktori lokal `.blood`. Pesan `Host session failed` muncul saat pengujian sengaja memakai kanal control yang harus ditolak.

Pengujian Viewer terbatas pada pencocokan byte H.264 terenkode dan metadata melalui loopback IPv4 di satu Mac. Dekode dan tampilan Viewer berada di luar cakupan 0031.
