# Uji akhir 0033 pada macOS

**Lulus.** Pada 28 Desember 2026, penguji menjalankan seluruh perintah satu per satu dari akar workspace di cabang `main` setelah [ulasan kedua](review-report.md). Kelima kriteria [spesifikasi 0033](../../specs/0033-sesi-desktop-macos-tanpa-python.md) terpenuhi pada macOS 27.3.1 (26C91) arm64, Blood 0.0.23, CMake native 4.5.1, Node v26.15.1 dan Chromium 161.0.8219.4. Direktori bin CMake dari mise berada di awal PATH.

Sebelum dan sesudah tes, HEAD adalah `aec4fdd011f75f0e506569aa6e407c20e2597fdd` dan `git write-tree` menghasilkan `30b8b319ea254e38022786a702ba3c82b986796d`, sesuai dengan 23 berkas yang diulas. Hanya `review-report.md` yang berubah di luar indeks. Sebelum menulis laporan ini, daftar berkas baru yang belum terlacak kosong.

## Perintah dan hasil

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `git diff --cached --check aec4fdd` | 0 | Pemeriksaan diff bersih. |
| `blood check` | 0 | `ok: check`. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 177/177 lulus tanpa tes dilewati atau ditolak. |
| `tests/e2e/desktop-macos.sh` | 0 | Tes konversi H.264, tujuh sesi dan 14 bind ulang UDP lulus. |
| `tests/e2e/desktop-clean-macos.sh` | 0 | Build bersih, 177/177, tes konversi, tujuh sesi dan 14 bind ulang UDP lulus. |
| `tests/e2e/input-macos.sh` | 0 | Dua sesi IPv4 mengonfirmasi 17 dan 42 serta mencocokkan IDR dan P. |
| `tests/e2e/viewer-macos.sh` | 0 | Tiga sesi positif dan enam kasus negatif lulus, termasuk buka ulang dan balasan ketika presentasi tertunda. |
| `scripts/receiver-test.sh` | 0 | Satu koneksi tiap sisi, satu SRTP PT 96 diterima dan satu SRTCP RR kembali. |
| `scripts/session-test.sh` | 0 | 19/19 lulus. |
| `scripts/video-test.sh` | 0 | 27/27 lulus. |
| `scripts/video-test.sh --main10` | 0 | 28/28 lulus. PT 110, yuv420p10le, 128 × 96, Y 513. |
| `scripts/package-test.sh` | 0 | 169/169 lulus dan klien eksternal lulus. |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | 2/2 lulus. Chromium membaca piksel AB dan menerima pong:17. Host menolak kanal control tanpa membalas. |
| `node scripts/browser-ipv4.mjs` | 0 | 38/38 lulus, termasuk loopback, LAN, pencabutan dan kedaluwarsa persetujuan. |
| `git diff --cached --check 3306131` | 0 | Pemeriksaan tambahan memakai basis historis dari laporan 0032. |

## Bukti per kriteria

* **AC-1.** Skrip bersih menyalin sumber ke direktori sementara dengan HOME dan BLOOD_PKG_CACHE kosong. PATH terbatas mengecualikan Python dan alat regresi. Blood memverifikasi tujuh dependensi. Checksum arsip OpenSSL, libsrtp dan usrsctp cocok. Host dan Viewer berupa Mach-O arm64 dengan simbol `_main` dan pustaka dinamis langsung dari sistem. Sampel proses saat video aktif menunjukkan kedua aplikasi tanpa anak.
* **AC-2.** Host memakai filter ScreenCaptureKit untuk ID jendela milik PID sendiri dan encoder VideoToolbox. Viewer memverifikasi dua posisi penanda pada 00 lewat Metal sebelum klik. Direktori sesi hanya memuat `offer`, `request` dan `answer`. Isi request sama dengan offer. Tes CoreMedia memeriksa byte SPS, PPS dan IDR, penyaringan SEI, batas 65.536 byte serta penolakan ukuran 65.537 byte dan data cacat.
* **AC-3.** Pada kedua rangkaian desktop, sesi pertama menghasilkan 17 dan sesi berikutnya mulai dari 00 lalu menghasilkan 42. Balasan kanal input versi 1 dan piksel 120 × 80 cocok. Pada pilihan 42, tiga gambar 00 masih tiba sesudah klik sebelum verifikasi berhasil. Viewer menolak kesalahan gambar dan balasan secara terpisah dengan kode 1 dan keluaran standar kosong. Kedua port setiap sesi bisa diikat lagi setelah proses keluar.
* **AC-4.** Pada kedua rangkaian, penutupan jendela aktif menghentikan tangkapan sesudah tiga gambar dan simulasi penolakan izin menghentikannya pada nol gambar. Host melaporkan pelepasan dan keluar 1. Viewer mencapai tenggat lalu keluar 1. Saat simulasi galat penghentian, Viewer memverifikasi 42 dan keluar 0. Host keluar 1 dengan `Capture release failed` tanpa pesan sukses. Build bersih berhasil mengikat ulang port 49443 dan 61423 pada kasus itu.
* **AC-5.** Seluruh regresi macOS dari [laporan 0032](../0032-viewer-macos-menampilkan-video-dan-input/test-report.md) lulus pada percobaan pertama. ID pengujian Chromium adalah `f8f586e8-8472-4c82-b285-8049371f2aba` untuk Host dan `0b49df25-74ff-4264-9d41-b515ded21978` untuk pengirim. Pesan `Host session failed` sesuai dengan penolakan kanal control. Blood memperingatkan bahwa workspace memakai cache pengguna dan mengabaikan direktori lokal `.blood`.

## Batas bukti

Pengujian memakai satu Mac dan satu jendela uji lokal. Pemeriksaan proses mengambil sampel saat sesi aktif. Penguji menyimulasikan penolakan izin dan galat penghentian tanpa mengubah izin sistem. Bind ulang menguji ketersediaan port setelah proses keluar. Pemeriksaan Metal mengukur piksel hasil render 120 × 80. Waktu tampil fisik dan kinerja 1080p60 berada di luar pengukuran. Tes ACK lama yang sempat gagal saat ulasan lulus dalam kedua pengujian 177/177 ini. Penyebab kegagalan sebelumnya masih belum diketahui.
