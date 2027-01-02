# Pengembangan dan verifikasi 0005

**Lulus, AC-1 sampai AC-4.** Tim melanjutkan [pekerjaan sebelumnya](resume-report.md) di `main` dari `a105503`. Kode ada di `9c3611b` dan tes di `e8a03fd`. Rancangan tetap sesuai [spesifikasi tunggal 0005](../../specs/0005-identitas-peer-dan-proteksi-transport.md). Daftar verifikasi berikut menjaga tautan spesifikasi tetap utuh.

Subagent Developer pertama dan kedua menggunakan GPT-6.3 Astra (high). Codex mengonfirmasi penugasan melalui metadata sesi. Pekerjaan implementasi terkoordinasi mengikuti panduan logika `develop`. Leader Astra menulis tes, mengintegrasikan draf Chromium, menjalankan verifikasi aplikasi dan menyusun [panduan integrasi](../../panduan-rtc.md#mengaktifkan-transport-terlindungi). Tidak ada perubahan dependensi, penyedia, skema atau kode acuan.

## Bukti runtime

| Kriteria | Tindakan | Hasil |
| --- | --- | --- |
| AC-1 | Jalankan `wire/fragments` dan `wire/lostFlight` di Chromium. Hilangkan pula rangkaian terakhir server pada dua peer native. | Chromium mengirim ClientHello dalam dua fragmen. Penghubung membalik urutan dan mengulang fragmen terakhir. Pada kasus kehilangan, satu datagram dibuang dan dua ServerHello teramati. Keduanya menghasilkan satu `Connected`, piksel AB dan jawaban kanal. Uji native pulih setelah kehilangan Finished. |
| AC-1, AC-2 | Tukar urutan DTLS dan respons balik ICE pada dua soket lokal. Majukan tenggat di batas pemanggilan `poll`. | Dua urutan berhasil tepat sekali. DTLS yang sudah selesai tidak terkena tenggat pertukaran. Izin yang habis menghasilkan `ConsentExpired`. ClientHello yang terlambat menghasilkan satu `HandshakeTimeout` lalu `Closed`. |
| AC-2 | Jalankan `wire/mismatch`, `wire/activeMismatch` dan uji penyedia tanpa sertifikat, dengan profil berbeda serta penolakan konteks kedua. | Kedua sidik salah menghasilkan `IdentityMismatch`, nol frame dan nol pesan. Penyedia mengenali ketiadaan sertifikat di dua peran. Penolakan profil atau pemasangan tidak menyisakan konteks parsial dan menahan I/O aplikasi. |
| AC-3 | Tawarkan kedua peran di `wire/bundle` dan `wire/activeBundle`. Periksa statistik penerima, piksel dan balasan. Bandingkan vektor libSRTP. | Setiap sesi menerima 50 paket Opus, dua frame H.264, SR video dan audio, satu pembukaan kanal dan satu balasan. Keluaran SRTP dan SRTCP cocok per byte. Dua SSRC melewati 65535 ke 0 dalam kedua arah. |
| AC-4 | Kirim RR melalui UDP sebelum izin, dari port berbeda, dengan tag rusak, pada arah terbalik, berulang dan terlalu lama. Kirim pula gabungan dengan SDES rusak. | Tidak ada peristiwa atau tambahan RR. Umur 63 diterima dan 64 ditolak. Laporan baru tetap diterima sesudah penolakan. Sumber ke 17 tidak menggusur riwayat 16 sumber aktif. |

Pemeriksaan tambahan di salinan sementara mengaktifkan kanal dalam penawaran dan menyisipkan kesalahan hanya di batas penyedia. `BLOOD_NO_VERDICT_CACHE=1 blood test -k acceptance_faults --engine native` lulus satu tes berisi enam kombinasi. Dalam tiap peran, `poll` memberi `IdentityMismatch` saat sertifikat absen dan `Protection` saat tidak ada profil bersama atau pembuatan konteks penerima gagal. Tidak ada `Connected`. Salinan uji dan pemicu kesalahan ini tidak disertakan dalam pustaka.

## Perintah

Darwin arm64, Blood 0.0.23, Apple clang 21, OpenSSL 3.5.10, libSRTP 2.8.3, usrsctp 0.9.5.0, Node 26.15.1 dan Chromium 161.0.8219.4. Semua perintah berakhir dengan kode 0.

| Perintah | Hasil |
| --- | --- |
| `blood check`, `blood lint` | Lulus, nol temuan |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 56 lulus, termasuk tujuh tes 0005 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 56 lulus, nol dilewati |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror -fsyntax-only native/transport.c native/sctp.c` | Lulus |
| `node --check scripts/browser-ipv4.mjs` | Lulus |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test && .blood/transport_test` | Lima kelompok lulus |
| `node scripts/browser-ipv4.mjs` | 26 lulus, ID `4470f8e5-bde8-4f1d-b3f6-2493228bd418` |
| `node scripts/browser-ipv4.mjs --release` | 26 lulus, ID `6a1deb72-21bf-456a-834e-5b0e46741ccf` |

Draf pertama uji fragmen mengasumsikan satu ClientHello utuh. Chromium sudah mengirim dua bagian. Uji kini menangani kedua bentuk masukan dan memeriksa pemulihan setelah urutannya dibalik. Uji berlangsung pada satu komputer. Pengujian peramban lain dan perangkat terpisah mengikuti scope kompatibilitas. Interpretasi umpan balik RTCP lanjutan tetap di 0009.

Kotak pengembangan, tiga rincian dan verifikasi pada [scope](../0005-identitas-peer-dan-proteksi-transport.md) dicentang setelah pemeriksaan. Penilaian independen dan pengujian ulang memakai revisi terintegrasi.

## Verifikasi ulang 27 Desember 2026

[Tinjauan pertama](review-report.md) membatalkan penilaian awal AC-4 dan meminta perbaikan laporan pengirim serta cakupan uji. Developer ketiga (GPT-6.3 Astra high) memperbaiki kode di `f6c8e03`. Leader menambahkan empat regresi dan catatan masalah di `0fa388d`. Pada salinan `2ca6803` dengan tes yang dapat dijalankan di revisi lama, dua dari sepuluh tes gagal sesuai temuan.

* [BUG-001](bugs/BUG-001.md) — TWCC terpotong dalam datagram gabungan semula menaikkan hitungan RR dari 0 menjadi 1. Kini seluruh struktur diperiksa sebelum penghitung berubah. Laporan baru yang valid tetap diterima.
* [BUG-002](bugs/BUG-002.md) — Paket SRTCP lama berukuran 42 byte. Peer kini membuka paket 62 byte dan memeriksa SR beserta SDES dengan CNAME yang sama seperti di SDP.
* [BUG-003](bugs/BUG-003.md) — Tes mencakup batas antrean 64 paket Opus, hasil pengiriman sibuk, serta jadwal laporan pada 499 dan 500 ms. Kondisi soket sibuk disimulasikan pada fungsi penanganan hasil pengiriman.

Semua perintah di atas diulang dan keluar dengan kode 0. Pemeriksaan Blood dan lint bersih. Kedua mode Blood lulus 60 tes, termasuk 11 tes 0005. Pemeriksaan sintaks C dan Node serta lima kelompok uji native lulus. Chromium lulus 26 skenario pada mode biasa (`9d7a0d1d-feca-4c5e-bbfc-59cb0eeefb7d`) dan 26 pada mode rilis (`bb8258c7-2ad8-449d-924b-0fc95731aa69`). Pemeriksaan enam kombinasi kegagalan penyedia di salinan sementara juga lulus. Berkas kode dan tes yang diperbaiki tidak berubah selama pengujian.
