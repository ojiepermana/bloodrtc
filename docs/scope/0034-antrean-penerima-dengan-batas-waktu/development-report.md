# Verifikasi 0034 pada macOS 27.3.1 arm64

Astra memimpin dari main di `9f2137c`. Subagen Astra meninjau arsitektur dan Sol memeriksa silang [kontrak](../../specs/0034-antrean-penerima-dengan-batas-waktu.md). Sol menulis implementasi dan tes dalam tugas terkoordinasi. Metadata Codex mengonfirmasi gpt-6.3-astra xhigh untuk arsitektur dan gpt-6.2-sol high untuk pengembangan. Pengguna meminta satu commit setelah semua pemeriksaan dan pembaruan graf.

## Bukti pada Blood 0.0.23

| Kriteria | Pemeriksaan | Hasil |
| --- | --- | --- |
| AC-1 sampai AC-3 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` | 185/185 dijalankan. Dua sesi SRTP menghasilkan byte IDR yang sama dengan urutan biasa dan marker lebih awal. Putaran u16 dan u32, batas 499 dan 500 ms, penanda hilang, 63 paket, 256 KiB, empat waktu tertunda, penutupan dan kepemilikan lulus. |
| AC-4 | `tests/e2e/desktop-macos.sh` | Sesi biasa dan tertahan menghasilkan piksel 17. Konfirmasi tiba selama jeda 706 ms. Dua penggantian, RTP dari 117000 ke 135000. Pengambilan pertama cocok dengan hasil terbaru. Metal memeriksa 120 × 80. Pilihan 42 dan kasus kegagalan juga lulus. |
| AC-5 | `tests/e2e/input-macos.sh`, `tests/e2e/viewer-macos.sh` | Pilihan 17 dan 42, IDR dan P, dekode, tampilan, sesi ulang dan penolakan kesalahan lulus. |
| AC-5 | `scripts/receiver-test.sh`, `scripts/session-test.sh`, `scripts/video-test.sh` dan `scripts/video-test.sh --main10` | Kedua sisi tersambung sekali, SRTP dan RR diterima. 19, 27 dan 28 tes lulus. Main 10 menghasilkan Y=513. |
| AC-5 | `scripts/package-test.sh` | 177/177 serta klien eksternal lulus. |
| AC-5 | `node scripts/browser-ipv4.mjs --host --release` | Chromium 161, 2/2. Piksel AB dan pong:17, penolakan control dan kedua port kembali tersedia. |
| AC-5 | `node scripts/browser-ipv4.mjs` | Chromium 161, 38/38 termasuk pencabutan dan kedaluwarsa persetujuan. Run 4d25ceb9-eec2-4a43-9796-35db6733f507. |

Semua perintah keluar dengan kode 0. Gangguan paket diuji di jalur SRTP lokal dan waktu batas melalui jam yang dikendalikan dalam tes. Jeda desktop menunda pengambilan frame, sementara decoder dan renderer memakai jalur macOS biasa.

## Perbaikan atas ulasan pertama

Sol mereproduksi kedua temuan mayor dengan `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0034 AC-2'`. Dua dari tujuh tes gagal sebelum perbaikan. Receiver kini melewati sisa gambar yang sudah dibuang tanpa melompati gambar sebelumnya yang masih dapat dipulihkan. Saat mencari marker, Receiver menentukan alasan per gambar dari kedatangan pertama waktu RTP terkait. Tes juga membedakan hitungan kapasitas dan kerusakan NAL.

Setelah perbaikan, Sol menjalankan 188/188 tes tanpa cache. Pada pengulangan Astra, satu tes 0004 gagal di `ice_tests.blood:451` saat menunggu Connected dalam 25 ms. Tiga percobaan terpisah dengan mesin native lalu seluruh 188 tes lulus tanpa perubahan. Penyebab belum diketahui. Uji desktop mencatat konfirmasi 17 selama jeda 707 ms, tiga penggantian dan RTP 117000 menjadi 144000. Gambar pertama dan piksel Metal cocok.

Pada tes paket, pemeriksaan RR 0005 sempat menghasilkan DisconnectReason tag 2. Tiga pengulangan terpisah dan pengujian paket ulang lulus 180/180 beserta klien eksternal tanpa suntingan. Penyebab belum diketahui. Seluruh 12 perintah pada tabel akhirnya lulus pada kode perbaikan, termasuk dua skenario Host dan 38 skenario Chromium IPv4.

## Perbaikan atas ulasan kedua

Tes baru pertama kali gagal dengan satu gambar kedaluwarsa dari dua yang diharapkan. Sol menahan gambar yang telah mencapai tenggat agar jalur pengosongan biasa tidak salah menentukan alasan. Pada usia gambar kedua 499 ms, hasilnya satu kedaluwarsa dan satu terputus. Pada 500 ms, dua kedaluwarsa. Kedua urutan marker lulus.

Verifikasi Astra tanpa cache lulus 189/189. Desktop 17 terkonfirmasi dalam jeda 706 ms, tiga penggantian, RTP pertama 144000 sesuai hasil terbaru. Tes paket 0011 tentang reservasi fragmen sempat menghasilkan DisconnectReason tag 2. Tiga pengulangan terpisah serta paket ulang 181/181 dan klien eksternal lulus tanpa suntingan. Penyebab belum diketahui.

## Perbaikan atas ulasan ketiga

Sol mereproduksi IDR terpotong sebelum perbaikan. Paket berurutan dengan waktu mundur atau ambigu kini menggugurkan rakitan aktif sekali. Pengujian mencakup urutan 1, 2, 3 maupun 1, 3, 2, paket lama, pemulihan dan pemeriksaan tenggat lewat statistik saja.

Astra menjalankan ulang 12 perintah pada tabel tanpa kegagalan. Seluruh 192 tes workspace berjalan tanpa cache, 184 tes paket dan klien eksternal lulus. Selama jeda 705 ms, konfirmasi pilihan 17 tiba dan tiga gambar tergantikan. Gambar pertama memiliki waktu 144000 sesuai hasil terbaru. Chromium Host lulus 2/2 dan IPv4 38/38 pada run 06a009e4-99f0-4c7c-bdd6-114d4d5b1b14.
