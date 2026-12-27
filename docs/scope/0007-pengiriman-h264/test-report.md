# 0007 · Hasil uji pengiriman H.264

**PASS untuk AC-1 sampai AC-4, BUG-001 dan BUG-002 pada 27 Desember 2026 (UTC).** Dalam mode debug dan release, masing-masing 67 tes Blood, dua tes penerima SRTP dan 30 skenario Chromium lulus. Delapan tes regresi sesi juga lulus dalam mode debug.

## Lingkungan dan eksekusi

Penguji independen `test7` menjalankan rangkaian yang tersedia pada `main` di `11d22dc` dengan direktori kerja bersih. Lingkungan memakai macOS 27.3.1 arm64, Blood 0.0.23, Node.js 26.15.1 dan Chromium 161.0.8219.4. Kedua proses Chromium berjalan paralel dengan biner probe terpisah. Pengujian jaringan mencakup IPv4 loopback dan alamat LAN pada mesin yang sama.

| Perintah dari akar paket | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Ketiga panduan tersedia | 0 masing-masing |
| `git diff --check d5a3652 HEAD` | Lulus | 0 |
| `blood check`, `blood lint` | Pemeriksaan lulus, satu saran lint | 0 masing-masing |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 67/67 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 67/67 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0007` | 4/4 lulus, bagian dari 67 tes | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native -k 0007` | 4/4 lulus, bagian dari 67 tes | 0 |
| `./scripts/video-test.sh` | 2/2 lulus | 0 |
| `./scripts/video-test.sh --release --engine native` | 2/2 lulus | 0 |
| `./scripts/session-test.sh` | 8/8 lulus | 0 |
| `node scripts/browser-ipv4.mjs` | 30/30 lulus, ID `ae011a32-80a0-478d-940d-3ba223b1103a` | 0 |
| `node scripts/browser-ipv4.mjs --release` | 30/30 lulus, ID `094149c7-36bd-4fe4-a69e-4888a6c37768` | 0 |

Blood mencatat 0 gagal, 0 dilewati dan 0 ditolak. Semua skenario Chromium dijalankan. Blood memakai cache pengguna dan memperingatkan bahwa direktori lokal `.blood` diabaikan untuk penyimpanan ruang kerja. Lint memberi saran `large_copy_struct` karena `VideoFrame` memakai `Copy` dan berukuran 72 byte dengan ambang 64 byte.

## Bukti untuk [spesifikasi 0007](../../specs/0007-pengiriman-h264.md)

| Kriteria | Pengamatan |
| --- | --- |
| AC-1 · Lulus | Negosiasi bawaan memilih H.264 mode 1 dengan profil `64001f` pada PT 108. Mode 0 dan profil rusak tersisih. PT 108 mengalahkan PT 109 pada skor sama. Tawaran yang hanya berisi mode 0 menghasilkan `NoVideo`. Penerima membaca PT 108 dan waktu RTP 90000. |
| AC-2 · Lulus | Setelah NAL kedua AVCC dipotong satu byte, pengirim mengembalikan `InvalidFrame`, antrean tetap kosong dan nomor urut tetap 65535. Penerima membuka SRTP dan mencocokkan kedua NAL dari AVCC dan Annex B dengan byte sumber. |
| AC-3 · Lulus | Pada batas muatan 1180 byte, SPS dan PPS kecil membentuk satu STAP-A sebelum tiga FU-A untuk IDR. Ukuran gabungan 1181 byte menghasilkan dua paket parameter terpisah lalu tiga FU-A. SPS 1181 byte menghasilkan dua FU-A sebelum PPS dan gambar utuh. |
| AC-4 · Lulus | Penerima memulihkan header dan 2999 byte isi IDR. NAL 1180 byte tetap utuh dan NAL 1181 byte terpecah dua dengan urutan paket 65535, 0, 1. SSRC dan waktu tetap sama, muatan maksimal 1180 byte dan hanya paket terakhir setiap frame membawa marker. |

Pada `LAN/input` di kedua mode, Chromium menampilkan gambar merah Annex B 320 × 240 lalu gambar biru AVCC 1280 × 720 dengan SPS dan PPS dari encoder. Probe mencatat `A 4`, `INPUT 1`, `B 4`, `pixels=AB` dan `decoded=2`. Pemeriksaan kanal data juga memastikan balasan sampai ke browser.

## Regresi hasil tinjauan

* [BUG-001](bugs/BUG-001.md) lulus. Empat pasangan SPS/PPS dengan tipe salah atau bit terlarang menghasilkan `InvalidFrame`. Nomor urut tetap dan satu paket yang menunggu tetap identik hingga tingkat byte.
* [BUG-002](bugs/BUG-002.md) lulus. Pada MTU 41, tambahan satu byte SPS membuat kebutuhan mencapai 2049 paket dan menghasilkan `FrameTooLarge`. Saat satu slot terpakai, permintaan 2048 paket menghasilkan `QueueFull`. Kedua penolakan mempertahankan panjang antrean dan nomor urut. Setelah paket lama terkirim, pengirim menerima 2046 fragmen SPS, satu PPS dan satu gambar sekaligus.
