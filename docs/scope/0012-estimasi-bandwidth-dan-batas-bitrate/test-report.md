# 0012 · Hasil uji estimasi bandwidth dan batas bitrate

**Lulus untuk AC-1 sampai AC-4.** Penguji independen `test12` menjalankan pengujian tugas `bwe` pada `main` di `e140455` dengan basis `ebf923b` dan pohon kerja bersih. Lingkungan memakai macOS arm64, Blood 0.0.23, Apple clang 21.0.0 dan Node.js 26.15.1. Leader Astra menjalankan pengujian Chromium. Penguji memeriksa hasil dan kesesuaian sumbernya.

## Hasil eksekusi

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Panduan terbaca | 0 masing-masing |
| `blood check` | Lulus | 0 |
| `blood lint` | Saran `large_copy_struct` pada `VideoFrame` berukuran 72 byte dengan ambang 64 byte | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 105/105 lulus, termasuk 14 tes berlabel 0012 | 0 |
| `scripts/video-test.sh --main10` | 12/12 lulus, termasuk dua tes penerima 0012. PT 110 Main 10 menghasilkan 128×96, Y=513 | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi berhasil | 0 |
| `.blood/transport_test` | 5/5 lulus | 0 |
| `cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_bwe.c tailrtc/src/bwe.c -o /tmp/rtc12testref` | Kompilasi pembanding berhasil | 0 |
| `/tmp/rtc12testref` | `test_bwe: PASS` | 0 |
| `node scripts/browser-ipv4.mjs` (Astra) | Chromium 161.0.8219.4 lulus 30/30 skenario | 0 |
| `shasum -a 256 -c /tmp/rtc12readysha` | 34/34 berkas cocok | 0 |
| `git diff --name-status 59e75ca` | Hanya [laporan ulasan](review-report.md) yang berubah | 0 |
| `git diff --check ebf923b..e140455` | Lulus | 0 |

Log `/tmp/rtc12readybrowser` dengan ID `45f49ade-a602-4174-aeb2-64c9c368308e` mencatat 13 skenario wire, 9 loopback, 7 LAN dan 1 delayed-consent. Pada `wire/bundle`, Chromium membaca ekstensi TWCC 3, mendekode dua gambar (`pixels=AB`) dan aplikasi menerima satu input. Semua rangkaian selesai dengan nol kasus gagal atau dilewati.

## Hasil menurut [spesifikasi 0012](../../specs/0012-estimasi-bandwidth-dan-batas-bitrate.md)

| Kriteria | Harapan | Pengamatan |
| --- | --- | --- |
| AC-1 | Terapkan batas sebelum dan selama sesi serta samakan statistik dan callback. | Minimum 800 kbps dengan maksimum 500 kbps menghasilkan 800 kbps. Pembaruan ke 5–6 Mbps menghasilkan callback 5 Mbps. Dua nilai nol mempertahankan target. Setelah penutupan, perubahan mengembalikan `Closed`. |
| AC-2 | RTT awal dapat menaikkan target sebelum `Connected`. Frame yang terlalu besar menurunkannya. | Untuk RTT 0, 8, 15 dan 20 ms, target masing-masing 4, 12, 10 dan 4 Mbps. RTT 9 ms dengan maksimum 30 Mbps menghasilkan 18 Mbps. Pada RTT 8 ms, maksimum baru 6 Mbps memberi laju 1.875 byte/ms. Frame 2.049 paket menghasilkan `FrameTooLarge` dan target 4,5 Mbps. Tanpa TWCC, peer tetap membuka video RTP 72. |
| AC-3 | Cocokkan setiap kiriman sekali dan abaikan laporan rusak. | Delta terpotong, rangkaian berlebih dan padding salah mempertahankan penghitung nol dan target 4 Mbps. Setelah nomor 65.535 berputar, koreksi kehilangan dan pengulangan tetap menghasilkan empat paket, 406 byte dan kemajuan acuan 64 ms. Tiga paket video dan tiga RTX diakui sekali dengan total 198 byte. |
| AC-4 | Target dan laju kirim mengikuti kemacetan serta pemulihan dalam batas aplikasi. | Pada 20, 35 dan 60 putaran, target naik melewati 4 Mbps, turun bersama laju kirim saat antrean tumbuh, lalu naik lagi. Total 700 paket dan 840.000 byte dalam skenario berbatas 0,3–20 Mbps. Dua laporan kehilangan masing-masing 20 paket dan satu pengulangan melalui SRTCP memicu satu callback penurunan. |

Ketiga regresi [BUG-001](bugs/BUG-001.md) lulus. Setelah nomor 1 dipakai ulang pada kiriman 65.537, dua laporan lama tanpa acuan sebelumnya mempertahankan nol byte. Dengan acuan 11 dan jeda hampir 20 detik, laporan beracuan 12 mempertahankan 300 byte. Laporan beracuan 323 menambahkan 800 byte sekali. Laporan lama yang tumpang tindih juga mempertahankan waktu kedatangan dan target.

[Tes Blood](../../../bwe_tests.blood) memakai jejak waktu terkendali. [Tes penerima](../../../scripts/video-test.sh) memakai peer IPv4 lokal. Pengujian mengukur arah perubahan estimasi pada jejak tersebut. TWCC tidak membawa nomor generasi sehingga laporan sah yang waktunya ambigu dapat diabaikan setelah nomor dipakai kembali.
