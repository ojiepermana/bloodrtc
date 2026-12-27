# 0003 · Hasil pengujian jawaban SDP untuk beberapa bagian media

**Lulus, 27 Desember 2026 (UTC).** Keempat kriteria [spesifikasi 0003](../../specs/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) terpenuhi. Kedua mode Blood masing-masing menjalankan 35 tes yang sama, termasuk 18 tes khusus 0003. Chromium meluluskan 19 skenario. Tidak ada tes yang gagal, dilewati atau ditolak.

## Pelaksanaan

`tester-sdp-1` menguji cabang `main` pada `2cd00c46280dbe271cb9907b06ea70f2c9b54682`. Selisih terhadap `aefa3d8` mencakup 18 berkas. Sejak `4526a85`, hanya laporan tinjauan yang berubah. Direktori kerja bersih sebelum pengujian.

Lingkungan lokal memakai macOS 27.3.1 arm64, Apple Clang 21.0.0, Blood 0.0.23, Node.js 26.15.1 dan Chromium 161.0.8219.4 melalui Playwright. Pengujian Chromium memiliki `run_id` `02dc0e0d-ee48-482e-8261-208d4e370565`.

| Perintah dari akar paket | Hasil | Kode keluar |
| --- | --- | --- |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Sintaks C lulus tanpa diagnostik | 0 |
| `blood check` | Pemeriksaan paket lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 35 dijalankan, 35 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 35 dijalankan, 35 lulus | 0 |
| `blood lint` | 0 temuan | 0 |
| `node --check scripts/browser-ipv4.mjs` | Sintaks JavaScript lulus | 0 |
| `node scripts/browser-ipv4.mjs` | 19 dari 19 skenario lulus | 0 |

Blood memperingatkan bahwa penyimpanan ruang kerja memakai cache pengguna dan mengabaikan direktori lokal `.blood`. Kedua perintah tes menonaktifkan cache hasil.

## Kriteria penerimaan

| Kriteria | Hasil yang diharapkan | Hasil pengamatan |
| --- | --- | --- |
| AC-1 | Setiap bagian mempertahankan posisi dan MID. Bagian yang ditolak keluar dari grup dan memakai port nol. | Dalam `wire/extra`, ketiga bagian tetap di posisi semula. Audio dan video kedua berport nol. Hanya video pertama berada dalam grup. Chromium menampilkan gambar merah lalu biru. |
| AC-2 | Urutan grup mengikuti tawaran. Audio berport nol dengan `bundle-only` dapat diterima. | Pada `wire/bundle`, audio tetap di posisi pertama dan urutan grup tetap `1 0 2`. Video menjadi pemilik transport dan memuat satu-satunya kandidat lokal. Chromium melaporkan `recvonly` untuk audio dan video. |
| AC-3 | Pengirim memakai arah, PT, ekstensi dan umpan balik yang disepakati sejak paket pertama. | Perantara UDP membaca PT 112 dan ID TWCC 3 pada paket video pertama di kedua skenario. ID jeda pemutaran bernilai 9 pada `bundle` dan 5 pada `extra`. Blood memeriksa pasangan RTX serta pemilihan NACK, PLI, FIR dan TWCC. Pada `wire/inactive`, pengiriman menghasilkan `Disabled` setelah terhubung. Perantara mencatat nol paket media dan kanal data berhasil bertukar pesan. |
| AC-4 | Tawaran yang gagal mempertahankan sesi agar bisa dicoba kembali. | Dalam `bundle` dan `extra`, MID ganda menghasilkan `InvalidOffer` dan profil video yang tidak didukung menghasilkan `NoVideo`. Probe tetap di `Bound` pada port yang sama, lalu tawaran sah berhasil terhubung. Blood juga menolak sembilan bagian, transport yang tidak lengkap, audio saja dan H.264 mode 0. Setelah `AnswerFailed`, percobaan berikutnya berhasil tanpa membawa pilihan sebelumnya. |

## Regresi dan batas pengamatan

Keempat kasus [BUG-001](bugs/BUG-001.md), [BUG-002](bugs/BUG-002.md), [BUG-003](bugs/BUG-003.md) dan [BUG-004](bugs/BUG-004.md) lulus pada kedua mode Blood. Tes memeriksa benturan PT Opus dengan video atau RTX, konflik ID ekstensi, batas 16 tujuan UDP unik pertama dan kesetaraan angka PT dengan nol di depan.

Sebanyak 16 skenario Chromium lainnya mencakup lima skenario pada masing-masing jalur loopback dan LAN, dua ukuran pesan besar serta empat skenario melalui perantara UDP. Sidik sertifikat yang salah menghentikan sesi sebelum media terkirim. Pencabutan dan kedaluwarsa izin pengiriman ICE masing-masing menghentikan sesi sekali dengan nol datagram aplikasi terlambat. Pengikatan ulang port berhasil pada seluruh 19 skenario saat proses pengirim masih hidup.

Browser dan probe berjalan pada satu komputer. Jalur LAN memakai alamat IPv4 antarmuka lokal. Pemeriksaan audio mencakup negosiasi dan arah pengiriman dan penerimaan. Skrip memeriksa paket RTP dan hasil dekode untuk video saja.
