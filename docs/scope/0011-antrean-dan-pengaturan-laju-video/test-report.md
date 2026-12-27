# 0011 · Hasil uji antrean dan laju video

**Lulus untuk AC-1 sampai AC-4.** Penguji independen `test11` menjalankan pengujian pada `main` dengan direktori kerja bersih untuk perubahan `8b8079d..90d6032`. Lingkungan memakai Darwin 27.3.0 arm64, Blood 0.0.23 dan UDP IPv4 lokal.

## Hasil eksekusi

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood check` | Lulus | 0 |
| `blood lint` | Saran `large_copy_struct` untuk `VideoFrame` (72 byte, ambang 64) | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 92/92 lulus termasuk tujuh uji antrean dan laju video | 0 |
| `scripts/video-test.sh --main10` | 10/10 lulus termasuk empat uji penerima 0011. Dekode Main10 PT 110 menghasilkan 128×96, Y=513 | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi berhasil | 0 |
| `.blood/transport_test` | 5/5 uji transport lulus | 0 |
| `node scripts/browser-ipv4.mjs` (Leader) | Chromium 161.0.8219.4 lulus 30/30 skenario | 0 |

Penguji memeriksa log Chromium dari Leader di `/tmp/rtc11finalbrowser`. Ada 13 hasil PASS pada jalur wire, 9 loopback, 7 LAN dan 1 delayed-consent. Pada `wire/bundle`, Chromium mendekode dua gambar (`pixels=AB`) dan aplikasi menerima input. Pengiriman berhenti pada `wire/revoke` dan `wire/expire`. Perintah `shasum -a 256 -c /tmp/rtc11sha` mengonfirmasi 25/25 berkas cocok dan keluar 0. Perintah `git diff --stat 3ef87c2..90d6032` keluar 0 dan hanya menunjukkan perubahan dokumentasi.

## Hasil menurut [spesifikasi 0011](../../specs/0011-antrean-dan-pengaturan-laju-video.md)

| Kriteria | Harapan | Pengamatan |
| --- | --- | --- |
| AC-1 | MTU dan ekstensi menentukan jumlah fragmen yang sama saat reservasi dan pengiriman. | Pada MTU 60 dengan nol, satu dan dua ekstensi, penerima membuka 20, 26 dan 30 paket sesuai hasil penerimaan frame. Setiap rangkaian membawa 760 byte setelah header NAL. MTU 1 dan 40 menghasilkan `InvalidConfig`. |
| AC-2 | Tolak seluruh frame jika kurang satu slot. Terima semua paket jika ruang tepat. | Sisa 19 slot menghasilkan `QueueFull` tanpa perubahan antrean, nomor RTP atau TWCC. Sisa 20 slot menerima 20 paket. Batas 25/26 dan 29/30 juga lulus. |
| AC-3 | Batasi lonjakan dan ulangi datagram yang sama setelah soket sibuk. Catat sukses sekali. | Target 4 Mbps memberi kredit 10.500 byte dan pengisian 875 byte/ms hingga 50 ms per putaran. Pada EAGAIN, ENOBUFS dan EINTR, setiap pasangan percobaan membawa byte SRTP identik. Penerima membaca RTP 71 sampai 73 dan TWCC 201 sampai 203. Pengirim mencatat tiga sukses, total 96 byte. ENOBUFS menunggu 2 ms. |
| AC-4 | Buang paket setelah ambang waktu, minta keyframe dan turunkan target bila frame melampaui kapasitas. | Dua paket tertahan hingga 150 ms dan dibuang pada 151 ms. Penerima mendapat paket baru nomor 73. Saat kredit negatif, tiga paket bertahan sampai 180 ms saat beban berlebih atau 250 ms pada kondisi biasa, lalu dibuang 1 ms kemudian. Permintaan keyframe tertunda muncul pada 300 ms. Dua frame berisi 2.049 paket menghasilkan dua `FrameTooLarge`, antrean kosong dan satu penurunan target dari 4 ke 3 Mbps pada putaran I/O berikutnya. |

[Uji Blood](../../../pacer_tests.blood) memakai RTT dan status beban terkendali. [Uji penerima](../../../scripts/video-test.sh) mengendalikan jam dan kegagalan UDP pada salinan terisolasi serta memeriksa hasil melalui peer SRTP. Pengukuran ini mencakup perilaku antrean pada batas waktu. Estimasi bandwidth langsung mengikuti scope 0012. Semua kasus yang dijalankan lulus tanpa kasus terlewat.
