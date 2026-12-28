# Uji akhir 0032 pada macOS

**Lulus.** Kelima kriteria [spesifikasi 0032](../../specs/0032-viewer-macos-menampilkan-video-dan-input.md) terpenuhi di macOS 27.3.1 (26C91) arm64 dengan Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4. Penguji menjalankan perintah satu per satu dari akar workspace pada cabang `main` sesudah [ulasan kedua](review-report.md).

## Revisi

Basis `HEAD` adalah `33061317f186317c711d9b7544aa1a68a5f1b798`. Sebelum dan sesudah pengujian, `git write-tree` menghasilkan `32a210d8d4dc285fa3d7bc635cc3d35781f92535`, sama dengan pohon 21 berkas yang diulas. Sebelum penulisan laporan ini, hanya pembaruan `review-report.md` yang berada di luar indeks. Daftar berkas baru yang belum terlacak kosong.

## Hasil perintah

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `git diff --cached --check 3306131` | 0 | Tidak ada diagnostik. |
| `blood check` | 0 | `ok: check`. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 176/176 lulus, termasuk pemeriksaan piksel serta struktur Annex B sebelum dekode. |
| `tests/e2e/input-macos.sh` | 0 | Dua sesi IPv4 lama lulus. Host menerapkan 17 dan 42. Viewer memeriksa balasan serta byte IDR dan P pada tiap sesi. |
| `tests/e2e/viewer-macos.sh` | 0 | Sembilan sesi lulus. Tiga berhasil menampilkan pilihan. Enam menolak hasil sesuai harapan. |
| `scripts/receiver-test.sh` | 0 | Satu koneksi per sisi. Penerima menerima satu paket SRTP PT 96 dan pengirim menerima satu SRTCP RR. |
| `scripts/session-test.sh` | 0 | 19/19 lulus. |
| `scripts/video-test.sh` | 0 | 27/27 lulus. |
| `scripts/video-test.sh --main10` | 0 | 28/28 lulus. Dekode Main 10 menghasilkan PT 110, yuv420p10le, 128 × 96 dan Y 513. |
| `scripts/package-test.sh` | 0 | 169/169 lulus pada percobaan pertama dan klien eksternal lulus. |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | 2/2 lulus. Chromium membaca piksel AB dan menerima `pong:17`. Host menolak kanal control tanpa membalas. Kedua port dapat dipakai lagi. |
| `node scripts/browser-ipv4.mjs` | 0 | 38/38 lulus termasuk loopback, LAN, pencabutan dan kedaluwarsa persetujuan. |

## Bukti per kriteria

* **AC-1.** Host dan Viewer bertukar SDP di direktori privat yang hanya berisi `offer`, `request` dan `answer`. Setiap sesi memakai satu koneksi IPv4 lokal untuk video dan input. Sesudah gambar awal muncul, pengujian mengirim peristiwa tekan dan lepas ke tombol Blood UI. Host menerima pilihan melalui kanal `input`.
* **AC-2.** Host menerapkan pilihan versi 1 untuk 17 dan 42. Viewer membaca 96 sel dari area video hasil render Metal dan memeriksa balasan persis. Dalam dua sesi pertama, gambar terverifikasi sebelum balasan. Dalam sesi lambat, balasan tiba sebelum gambar ditampilkan. Viewer menolak gambar keliru pada `wrong-picture` dan balasan keliru pada `wrong-ack`.
* **AC-3.** Satu proses Viewer membuka dua jendela berturut turut. Setiap sesi dimulai dengan 00 biru berukuran 96 × 64. Setelah perubahan konfigurasi pada IDR, digit putih di atas hijau berukuran 120 × 80 menunjukkan 17 pada sesi pertama dan 42 pada sesi kedua. Pembukaan kedua memeriksa 00 kembali. Pemeriksaan piksel menunggu GPU menyelesaikan render ulang. Kasus `close` menutup jendela ketika UI belum mengambil hasil dekode kedua.
* **AC-4.** Saat presentasi tertahan 750 ms, Viewer menerima balasan 42 yang ditunda Host 400 ms. Pada `invalid`, verifikasi balasan 17 mendahului kegagalan dekode. Pada `invalid-late`, urutannya persis `Decode failed`, `Receipt verified 17`, lalu `Viewer session failed`. Pada `missing`, balasan sah tiba dan Viewer mencapai tenggat 10 detik. Keenam kasus negatif menghasilkan kode keluar Viewer 1 dan keluaran standar kosong. Antrean media menampung satu gambar dan UI mengelola satu pekerjaan dekode. Tes unit menerima 65.536 byte, menolak 65.537 byte dan memeriksa urutan, kelengkapan serta jenis NAL sebelum FFI.
* **AC-5.** Seluruh perintah keluar 0. Tidak ada tes gagal, dilewati atau ditolak oleh pelaksana tes. Blood memperingatkan bahwa penyimpanan workspace memakai cache pengguna dan mengabaikan direktori lokal `.blood`. Pesan `Host session failed` muncul saat pengujian sengaja memakai kanal control yang harus ditolak.

## Batas bukti

Pengujian memakai gambar acuan di satu Mac. Pembacaan piksel Metal memeriksa render ulang pengajuan jendela. Waktu tampil pada panel fisik dan laju 1080p60 berada di luar pengukuran ini. Uji penutupan membuktikan UI belum mengambil hasil. Pekerja VideoToolbox mungkin sudah selesai saat itu sehingga urutan pelepasan referensi UI lebih dahulu belum teruji secara deterministik.
