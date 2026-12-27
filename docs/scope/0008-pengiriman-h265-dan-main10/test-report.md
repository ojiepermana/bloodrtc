# 0008 · Hasil uji pengiriman H.265 dan Main10

**PASS untuk AC-1 sampai AC-4 serta regresi BUG-001 dan BUG-002 pada 27 Desember 2026 (UTC).** Penerima membuka SRTP lewat IPv4 dan mendekode gambar Main10 dari PT 110 dalam mode debug dan release.

## Lingkungan dan hasil

Penguji independen `hevc_test1` menjalankan pengujian dari akar paket pada cabang `main`, revisi `3a724c9`, dengan direktori kerja bersih. Lingkungan memakai macOS 27.3.1 arm64, Blood 0.0.23, Node.js 26.15.1, Chromium 161.0.8219.4 serta Python 3.11.18 di `.blood/hevc` dengan PyAV 18.1.1 dan libx265.

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Panduan tersedia | 0 masing-masing |
| `git diff --check bb51345 HEAD` | Lulus | 0 |
| `blood check` | Lulus | 0 |
| `blood lint` | Satu saran `large_copy_struct` untuk `VideoFrame` dengan `Copy` (72 byte, ambang 64 byte) | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 71/71 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 71/71 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0008` | 4/4 lulus, bagian dari 71 tes | 0 |
| `./scripts/video-test.sh --main10` | 4/4 lulus, dekode Main10 berhasil | 0 |
| `./scripts/video-test.sh --main10 --release --engine native` | 4/4 lulus, dekode Main10 berhasil | 0 |
| `./scripts/session-test.sh` | 8/8 lulus (debug) | 0 |
| `node scripts/browser-ipv4.mjs` | 30/30 lulus, ID `b3c21bff-7e47-449e-83f4-1254b1c839e6` | 0 |
| `node scripts/browser-ipv4.mjs --release` | 30/30 lulus, ID `90d1e535-e15a-4e4f-afc7-39e820b8173e` | 1 lalu 0 |

Blood melaporkan 0 gagal, 0 dilewati dan 0 ditolak. Blood memakai cache pengguna dan memperingatkan bahwa direktori lokal `.blood` diabaikan sebagai penyimpanan ruang kerja. Saat dua build probe dimulai bersamaan, Blood membatalkan build release dengan pesan `source was superseded by a newer owner` (kode 2, Node keluar 1) sebelum Chromium berjalan. Pengulangan setelah build debug selesai menjalankan seluruh skenario release.

## Bukti untuk [spesifikasi 0008](../../specs/0008-pengiriman-h265-dan-main10.md)

* **AC-1** · Preferensi H.265 dan Main10 sebelum `answer` memilih PT 110, `profile-id=2`, level 120 dan RTX 111. SDP dan statistik cocok. Setelah jawaban, perubahan preferensi Main10 menghasilkan `WrongState`. Preferensi Main10 saja mempertahankan H.264 PT 96.
* **AC-2** · Saat PT 110 mensyaratkan `sprop-max-don-diff=2`, pengirim memilih Main PT 108 tanpa RTX. Jika profil PT 108 dihilangkan, hasil profil tetap kosong. Saat kedua PT HEVC mensyaratkan DON, jawaban memilih H.264 mode 1. Jika H.264 juga hanya menyediakan mode 0, hasilnya `NoVideo`, fase tetap `Bound` dan statistik tanpa hasil negosiasi.
* **AC-3** · Pada batas muatan 1168 byte, HVCC dan Annex B menghasilkan AP berisi VPS, SPS dan PPS, dua FU untuk NAL 1170 byte, lalu NAL utuh. Penerima memeriksa header serta isi 1165 dan 3 byte terhadap sumber. VPS 1168 byte terkirim terpisah, VPS 1170 byte terpecah dua sebelum SPS dan PPS. Set tanpa VPS hanya mengirim gambar.
* **AC-4** · Penerima memeriksa PT 110, timestamp 90000, SSRC, nomor urut dan marker hanya pada paket terakhir tiap frame. Pada MTU 41, HVCC cacat, format AVCC untuk HEVC, VPS satu byte, kebutuhan 2049 paket dan permintaan 2048 paket saat satu slot terisi mempertahankan paket lama dan nomor urut. Setelah antrean kosong, 2048 paket diterima sekaligus.

Untuk AC-1 dan AC-4, libx265 menghasilkan satu gambar 10 bit. Dekoder hanya mendapat parameter dari AP dan gambar dari paket kedua di sisi penerima. Kedua mode mencetak `PT 110, Main 10, yuv420p10le, 128x96, Y=513`. Nilai Y berasal dari sampel pertama. Kedua uji `LAN/input` mencatat `pixels=AB`, `decoded=2` dan `INPUT 1`. Uji Chromium mencakup regresi H.264 dan kanal data melalui loopback serta alamat LAN pada mesin yang sama. Dukungan dekode HEVC di browser berada di luar pengujian ini.

## Regresi hasil tinjauan

* [BUG-001](bugs/BUG-001.md) · DON tanpa tanda sama dengan, nilai `0=2`, DON ganda dan profil ganda menyingkirkan PT 110 dan memilih PT 108. Masukan sah dengan spasi memilih PT 110 serta menormalkan `profile-id=2;sprop-max-don-diff=0;level-id=120`.
* [BUG-002](bugs/BUG-002.md) · Dalam kedua format, penerima mencocokkan seluruh AP termasuk header `[96, 18]`. LayerId minimum 2 berasal dari SPS dan TID minimum 2 berasal dari PPS.
