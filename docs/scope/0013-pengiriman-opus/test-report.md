# 0013 · Hasil uji pengiriman Opus

**AC-1 sampai AC-4 lulus.** Penguji independen `test13` menjalankan tugas `opus` pada `main` di `a15169f442f741f5b24bf94d7dbd7a375032f8b6` dengan basis `239898a`. Pohon kerja bersih saat pengujian. Sejak `bcf09fa`, hanya [laporan ulasan](review-report.md) yang berubah. Lingkungan lokal memakai Darwin 27.3.0 arm64, Blood 0.0.23, Apple clang 21.0.0 dan Node.js 26.15.1.

## Hasil menurut [spesifikasi 0013](../../specs/0013-pengiriman-opus.md)

| Kriteria | Harapan | Pengamatan |
| --- | --- | --- |
| AC-1 | Izin menerima Opus dan pilihan stereo terpisah. Video tetap sampai jika audio mati. | [Tes negosiasi](../../../audio_tests.blood) memilih PT 113 sesuai urutan pemetaan yang ditawarkan. Pada PT 111 tanpa parameter, petunjuk stereo mati meski jawaban memakai nilai bawaan 1. Masing-masing dari `stereo=1` dan `sprop-stereo=1` mengaktifkan petunjuk. Saat audio absen, PCMU, `sendonly` atau `inactive`, pengiriman memberi `Disabled` dan peer membuka H.264 PT 96. |
| AC-2 | Terima 1 sampai 1.200 byte dan pertahankan isi saat antrean penuh. | Muatan 1 dan 1.200 byte menghasilkan datagram 23 dan 1.222 byte. Saat 64 slot terisi, ukuran 0 memberi `InvalidAudio`, 1.201 memberi `TooLarge` dan paket sah berikutnya memberi `QueueFull`. Peer membaca 64 waktu RTP berurutan dengan selisih 960 tick. [Tes transport](../../../transport_tests.blood) juga memeriksa `NotReady` sebelum sesi terhubung. |
| AC-3 | Peer dapat membuka Opus saat anggaran video negatif. | [Tes penerima](../../../scripts/video-test.sh) menahan satu paket video dengan kredit −500. Peer membuka PT 111 pada SSRC audio, nomor 65.535 lalu 0 dan waktu 48.000 lalu 48.960. Kedua muatan tetap `F8 FF FE` sesudah pemanggil mengubah buffer. Riwayat RTX kosong. Video tiba setelah jam uji maju 5 ms. |
| AC-4 | Lepaskan slot setiap kali UDP dicoba dan hitung hanya kiriman sukses. | Setelah `EAGAIN` pertama, peer membuka paket kedua dengan marker. Statistik mencatat satu datagram 25 byte. Laporan RTCP mencatat satu paket, tiga oktet dan waktu 48.960. Semua 64 slot bisa diisi lagi. Saat versi berubah atau audio dimatikan, antrean kosong tanpa perubahan nomor, kiriman atau laporan. |

## Eksekusi dan bukti

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Panduan terbaca | 0 tiap perintah |
| `bash /tmp/13run > /tmp/13testlog 2>&1` | Seluruh langkah berikut lulus hingga pemeriksaan SHA-256 | 0 |
| `blood check` dan `blood lint` | Pemeriksaan lulus. Lint memberi saran lama `large_copy_struct` untuk `VideoFrame` (72 byte, ambang 64) | 0 tiap perintah |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 109/109 termasuk empat tes 0013 | 0 |
| `scripts/video-test.sh --main10` | 14/14 termasuk dua tes penerima 0013 dan regresi [BUG-001](bugs/BUG-001.md). Main 10 PT 110 menghasilkan 128×96, Y=513 | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` dan `.blood/transport_test` | Kompilasi berhasil, 5/5 lulus | 0 tiap perintah |
| `cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_sdp.c tailrtc/src/sdp*.c -o /tmp/13sdp` dan `/tmp/13sdp` | Pembanding C menghasilkan `test_sdp: PASS` | 0 tiap perintah |
| `git diff --check` dan `shasum -a 256 -c /tmp/13sha` | Bersih, 35/35 berkas sumber dan skrip cocok | 0 tiap perintah |
| `git diff --check 239898a..a15169f` | Bersih | 0 |
| `python3 /tmp/13fault.py` | Dua variasi sementara, 13/13 lulus untuk setiap variasi | 0 |
| `node scripts/browser-ipv4.mjs` (Astra) | Chromium 161.0.8219.4 lulus 30/30 skenario | 0 menurut Astra |

Untuk menindaklanjuti [ulasan](review-report.md), penguji mengganti `EAGAIN` pertama pada PT 111 dalam salinan sementara skrip penerima. Dengan `ENETUNREACH`, peer menerima paket kedua dan penghitung menunjukkan satu kiriman. Dengan `EBADF`, sesi melaporkan `Disconnected(.Io)` sekali lalu `Closed`. Antrean kosong dan penghitung paket audio tetap nol. Kedua variasi ini hanya dijalankan sementara.

Penguji memeriksa log Astra di `/tmp/13browser` dengan ID `e3390bc9-5105-40bd-bc1b-119aed638f9f` dan mencocokkan sumber lewat SHA-256. Log memuat 13 skenario wire, 9 loopback, 7 LAN dan 1 delayed-consent. Pada `wire/bundle` dan `wire/activeBundle`, Chromium masing-masing menerima 50 paket audio, membaca laporan audio dan video, serta mendekode dua gambar dengan `pixels=AB`. Aplikasi menerima satu input. Semua rangkaian selesai tanpa kegagalan atau kasus yang dilewati.
