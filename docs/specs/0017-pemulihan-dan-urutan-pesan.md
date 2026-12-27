# 0017. Pemulihan dan urutan pesan

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0017](../scope/0017-pemulihan-dan-urutan-pesan.md) · Beta

## Summary

Pengiriman publik mempertahankan urutan per kanal dan mencoba ulang data yang belum dikonfirmasi. Penerima dapat menyerahkan pesan utuh dari kanal lain meski nomor transmisi sebelumnya belum tiba.

## Context

SCTP memberi nomor transmisi (TSN) untuk seluruh asosiasi dan nomor pesan (SSN) per aliran. Celah pada satu urutan dapat terjadi tanpa ada celah pada urutan lainnya.

## Requirements

Sebagai pengembang aplikasi kendali, saya ingin klik dapat diterima sekali meski gerakan mouse pada aliran lain terlambat.

* **AC-1** Pesan keluar andal dan berurutan pulih dari kehilangan serta paket terbalik tanpa callback ganda.
* **AC-2** Saat ruang penerima nol, paling banyak satu penjajakan tertunda. Pengiriman biasa berlanjut ketika ruang tersedia.
* **AC-3** Pesan utuh berurutan pada `input` dapat diserahkan sebelum celah `mouse` tertutup. Salinan terlambat tidak mengulang pesan.
* **AC-4** `FORWARD-TSN` sah memajukan data yang ditinggalkan peer dan melepaskan pesan berikut yang memenuhi syarat.
* **AC-5** Konfirmasi selektif (SACK) yang ditarik mengembalikan beban kiriman sekali. Kanal interaktif mendapat SACK segera.

## Options considered

* **Menunggu seluruh TSN lengkap** menyederhanakan perakitan, tetapi dapat menahan klik karena satu gerakan yang hilang.
* **Melacak SSN dan penanda penyerahan per slot** membutuhkan keadaan tambahan dan memungkinkan aliran independen maju.

## Decision

Gunakan satu jendela kirim dan terima per asosiasi, ditambah urutan per aliran. Terapkan penyerahan awal terbatas seperti `sctp_handle_data`. Pemulihan tidak mengubah hasil API pengantrean 0016.

## Rationale

Dengan menyimpan penanda penyerahan, kemajuan TSN kumulatif dapat melewati pesan yang sudah diterima aplikasi tanpa memanggilnya lagi.

## Feature design

### Mesin kirim

| Keadaan | Sumber dan transisi |
|---|---|
| `pending → in_flight` | TSN `u32` berurutan dari INIT, SSN `u16` mulai 0 per aliran. Gunakan perbandingan serial saat berputar. Hanya penerimaan oleh DTLS memajukan posisi dan menambah byte belum dikonfirmasi |
| Jendela kirim | Batas awal kemacetan 65.536 byte. Ambil minimum dengan ruang dari INIT atau SACK. Saat ruang nol dan tidak ada data dalam penerbangan, izinkan satu fragmen penjajakan. Jangan tambah penjajakan sebelum yang lama diakui |
| SACK kumulatif dan blok celah | Periksa tag, panjang dan jangkauan terhadap TSN terkirim. Lepaskan slot sampai batas kumulatif. Di atasnya kurangi byte sekali untuk pengakuan baru, pertahankan slot. Bila pengakuan celah yang masih relevan ditarik, kembalikan byte dan aktifkan timer |
| Kehilangan | Tiga indikasi celah memicu pengiriman ulang cepat, maksimal delapan fragmen per SACK. Timer T3 mulai 200 ms sejak kiriman tertunda, berlipat hingga 1.000 ms. Saat habis, kecilkan jendela ke 4.096 byte dan ulangi maksimal 16 fragmen belum diakui dengan TSN sama |
| Kemajuan | Naikkan jendela dengan byte baru selama pertumbuhan awal, kemudian 1.024 byte per kemajuan, hingga 262.144. Saat kemajuan kumulatif, kembalikan waktu tunggu awal. Matikan T3 saat tidak ada data tertunda |

### Mesin terima

Hanya proses data sah dari asosiasi 0015. Simpan 128 slot di luar urutan dengan TSN lengkap dan tanda `delivered`. Paket di luar jendela atau duplikat hanya memicu SACK posisi kumulatif sekarang. Untuk celah, `input` dan `mouse`, kirim SACK segera. Untuk aliran biasa, kirim saat paket kedua atau setelah 20 ms, mana yang lebih dulu.

Tetapkan kapasitas penerimaan 262.144 byte data per asosiasi. Iklankan nilai itu lewat INIT atau INIT_ACK. SACK membawa `a_rwnd = kapasitas - byte unik yang masih disimpan`. Hitung isi slot di luar urutan dan rakitan parsial tepat sekali. Memindahkan fragmen ke rakitan membebaskan slot dan tidak menggandakan debit. Jangan mencadangkan semua slot untuk pesan masuk. Data berurutan dapat langsung masuk rakitan walau pesan memakai lebih dari 128 fragmen.

Ketika kapasitas habis, jangan mengakui data yang belum tersimpan. Sisakan ruang sebesar satu fragmen yang diharapkan dengan membatasi data di luar urutan. Saat pesan diserahkan atau dibuang, bebaskan byte dan kirim pembaruan SACK segera jika jendela nol terbuka kembali. Data yang sudah diserahkan lebih awal hanya menyisakan penanda tanpa debit isi.

Pesan satu fragmen tanpa kewajiban urutan boleh segera diserahkan. Pesan utuh berurutan boleh mendahului celah TSN bila SSN berikutnya tepat dan tidak ada perakitan fragmen aktif. Naikkan SSN sekali, tandai slot dan periksa lagi pesan berurutan pada aliran itu. Ketika TSN kumulatif menyusul, lewatkan slot bertanda. Rakitan beberapa pesan terfragmentasi yang saling berselang tetap di luar kontrak.

Bila `FORWARD-TSN` disepakati pada pembentukan, validasi seluruh pasangan aliran dan SSN. Hanya posisi kumulatif yang lebih baru dapat maju. Telusuri slot hingga TSN kumulatif baru dalam urutan TSN. Pada celah, batalkan hanya rakitan yang kehilangan bagian. Proses data tersimpan yang masih lengkap dari aliran lain sebelum melepas slot, lewati yang sudah diserahkan. Majukan SSN aliran yang disebut hingga satu setelah SSN yang dilewati tanpa mundur, periksa kembali slot setelah batas baru dan kirim SACK. Pengirim publik tidak menawarkan pembatalan per pesan.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-5 | Hilangkan satu fragmen dari 80 KiB, kirim tiga indikasi celah, lalu akui dan tarik satu pengakuan selektif. | Fragmen hilang diulang. Beban yang ditarik kembali satu kali, pesan dan penandanya diterima berurutan. |
| AC-2 | Buat ruang nol selama tiga putaran, lalu buka jendela lewat SACK sah. | Maksimal satu penjajakan belum diakui, antrean kemudian habis tanpa pengiriman ganda ke aplikasi. |
| AC-3, AC-5 | Tahan TSN 500 `mouse`. Masukkan 502 lalu 501 `input` dengan SSN 1 lalu 0. Setelah itu kirim 500 dan duplikat 501. | SACK segera. Input 0 dan 1 diterima sebelum 500, setiap pesan tepat sekali. |
| AC-4 | Lewati TSN dan SSN yang hilang lewat `FORWARD-TSN` lalu ulangi pesan kontrol yang sama. | Pesan berikut dilepas sekali. Nomor tidak mundur dan rakitan terputus tidak bocor ke callback. |
| AC-1, AC-2 | Kirim 256 KiB dalam 256 fragmen sambil menukar urutan beberapa kelompok. Tahan pelepasan rakitan penuh, lalu lanjutkan. | Rakitan tidak terhenti pada slot ke 128. Jendela nol terbuka lagi setelah pelepasan. Isi diterima sekali dan pesan baru dapat lewat. |
| AC-3, AC-4 | Hilangkan TSN 500 `mouse`. Simpan dua fragmen lengkap `input` pada 501 dan 502. Terima `FORWARD-TSN` 502 yang hanya melewati aliran `mouse`. | Dua fragmen `input` dirakit dan diserahkan tepat sekali sebelum slot dilepas. |

## Build plan

1. Tempuh jalur kirim hingga SACK dan uji jendela nol serta timer. (AC-1, AC-2)
2. Uji konfirmasi celah, penarikan konfirmasi dan pengiriman ulang cepat. (AC-1, AC-5)
3. Jalankan kasus dua aliran, pengabaian sah dan perputaran nomor dengan jam buatan. (AC-3, AC-4, AC-5)

## Consequences

**Perbedaan dari C** berupa pelaporan ruang terima bersih beserta isi slot tidak berurutan. Acuan mempertahankan lantai 65.536 byte pada SACK. Usulan memerlukan pemberitahuan saat ruang kembali tersedia. Memori pemulihan tetap terbatas. Aliran independen masih bisa tertahan oleh satu rakitan aktif. Penyerahan sekali berlaku dalam asosiasi hidup. `close` atau ABORT dapat membatalkan pesan yang telah masuk antrean tetapi belum dikonfirmasi.

## References

[Plan 4](../plan/04-datachannel.md) · [tailrtc_sctp_tick](../../tailrtc/src/sctp.c#L441) · [sctp_flush_tx](../../tailrtc/src/sctp_data.c#L99) · [sctp_handle_data](../../tailrtc/src/sctp_data.c#L454) · [FORWARD-TSN](../../tailrtc/src/sctp_data.c#L554) · [sctp_handle_sack](../../tailrtc/src/sctp_data.c#L613) · [Dua aliran](../../tailrtc/tests/sctp/partial_reliability.c#L287) · [Simulasi dua arah](../../tailrtc/tests/sctp/liveness.c#L3)

[RFC 9260](https://datatracker.ietf.org/doc/html/rfc9260) · [RFC 3758](https://datatracker.ietf.org/doc/html/rfc3758) · [RFC 8831](https://datatracker.ietf.org/doc/html/rfc8831)

Terkait dengan [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0016 · Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md).
