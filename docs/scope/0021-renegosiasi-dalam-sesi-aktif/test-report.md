# Pengujian 0021 · PASS

Tester `test21` menjalankan rangkaian uji yang sudah ditinjau pada `main` di `0879279d8d1724dfed41a59cc04f6ded7597a1cb`. Cakupan perubahan dimulai dari `fe7abe2` sesuai [ulasan independen](review-report.md). Lingkungan pengujian memakai macOS 27.3.1 arm64, Blood 0.0.23 (`d1b78d0b`), Node v26.15.1 dan Chromium 161.0.8219.4.

## Eksekusi

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | 0 masing masing | Panduan bahasa, pustaka dan daftar topik tersedia |
| `blood check` | 0 | `ok: check` |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 133 dari 133 lulus, termasuk tiga tes di `renegotiation_tests.blood` |
| `sh scripts/session-test.sh` | 0 | 13 dari 13 lulus, termasuk penutupan sebelum penerapan revisi |
| `sh scripts/video-test.sh` | 0 | 20 dari 20 lulus, termasuk enam revisi pada sesi aktif |
| `node scripts/browser-ipv4.mjs --dual --release` | 0 | 4 dari 4 lulus. Chromium mendekode dua gambar, mengembalikan input dan melepas port pada loopback dan LAN melalui IPv4 serta IPv6 |

Tidak ada kasus gagal, dilewati atau ditolak dalam rangkaian yang dipilih. Blood memakai penyimpanan di cache pengguna dan mengabaikan direktori lokal `.blood` untuk penyimpanan ruang kerja.

## Kriteria penerimaan

| Kriteria | Hasil yang diharapkan | Bukti yang lulus |
| --- | --- | --- |
| AC-1 | Opus dan arah video mengikuti tawaran terbaru | Penerima di `scripts/video-test.sh` memeriksa PT dan byte Opus saat stereo 111, mono 109 dan stereo 111 setelah jeda. Saat audio mati, PT kosong dan kiriman menghasilkan `Disabled`. Jeda video membuang paket tertunda, menahan jumlah kiriman pada empat dan menolak gambar baru. Saat aktif kembali muncul `RequestKeyframe`. |
| AC-2 | Media dan kanal melanjutkan sesi yang sama | Pada setiap revisi, port, SSRC, PT video 104 dan status kanal tetap. Penerima mencocokkan isi gambar serta urutan RTP saat aktif. Nomor video yang dibuang tetap terpakai. Pesan `down` dan `up` diterima dua arah pada semua tahap, termasuk saat video berhenti. |
| AC-3 | Tawaran yang mengubah identitas gagal tanpa memajukan versi | Perubahan MID, PT, codec, profil, RTX, ekstensi, umpan balik, ICE, sidik peer, peran dan parameter asosiasi menghasilkan `IncompatibleOffer`. Versi jawaban sah berikutnya tetap 3 pada uji pemetaan. RTX tetap 109 dan NACK saat jeda menghasilkan nol paket RTX. |
| AC-4 | Batas baru menunggu pesan lama selesai dan sesi video tetap tanpa SCTP | Penurunan dari 4.096 ke 1.024 byte menghasilkan `Busy` saat pesan masih mengantre dan setelah masuk jendela SCTP. Peer menerima 2.048 byte utuh. Setelah konfirmasi, 1.024 byte diterima dan 1.025 menghasilkan `TooLarge`. Bagian aplikasi baru pada sesi video mendapat port nol dan SCTP tetap mati. |
| AC-5 | Kegagalan dan penutupan menjaga konfigurasi terakhir | Saat `AnswerFailed`, satu paket audio tetap mengantre, statistik masih menunjukkan stereo 111 dan versi tetap 3. Kiriman besar setelah persiapan serta revisi basi menghasilkan `Busy`. Pada `scripts/session-test.sh`, penutupan sebelum publikasi menghasilkan `Closed`, versi tetap 2 dan audio tetap mati. |

Uji renegosiasi memakai dua peer Blood melalui UDP IPv4 lokal. Chromium menguji regresi pembentukan sesi awal. Dua saran dalam ulasan, perubahan parameter pada codec H.265 yang sama dan konfirmasi sebagian fragmen SCTP, berada di luar rangkaian ini.

## Pemeriksaan tambahan Leader

Kedua saran minor [review](review-report.md) diperiksa pada salinan sementara dari 0879279. `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test -k probe21` keluar 0 dengan dua tes lulus. Keduanya merupakan pemeriksaan sekali jalan di luar rangkaian regresi permanen.

* Main10 PT 110 menerima urutan terbalik dari profile-id=2 dan level-id=120. Penambahan tier-flag=1 pada PT itu menghasilkan IncompatibleOffer dan versi bertahan di 3.
* Setelah pengiriman 2.048 byte, adapter uji memasukkan SACK kumulatif ke handle_sack sampai fragmen DATA pertama. Dengan satu fragmen tersisa, batas 1.024 menghasilkan Busy dan batas 4.096 tetap berlaku pada versi 2. SACK terakhir memungkinkan revisi ke versi 3. Adapter awal diperbaiki agar memakai awalan streamly_rtc_ dan memperhitungkan ACK DCEP yang mendahului DATA.
