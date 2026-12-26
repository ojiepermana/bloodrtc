# 0023. Statistik sesi untuk aplikasi

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0023](../scope/0023-statistik-sesi-untuk-aplikasi.md) · Beta

## Summary

Aplikasi membaca satu salinan keadaan sesi dan penghitung lokal. Nama dan satuan membedakan frame diterima, laporan dicoba, dan kiriman UDP berhasil. Penerimaan di browser diukur terpisah.

## Context

Pustaka C menggunakan akhiran `sent` untuk kejadian berbeda. Pembuangan juga dapat menghitung satu frame gagal atau sejumlah slot terlepas. Tanpa definisi, dua hasil yang benar bisa terlihat bertentangan.

## Requirements

Sebagai pengembang aplikasi, saya ingin menjelaskan selisih antara masukan encoder, pengiriman lokal dan pemutaran di peer tanpa menebak arti penghitung.

* **AC-1** Salinan memiliki status terpisah untuk ICE, DTLS, koneksi, SCTP dan kanal balasan serta hasil negosiasi terbaru yang berhasil.
* **AC-2** Penghitung frame dan keyframe naik saat penerimaan penuh. Paket dan byte video naik saat sukses UDP, termasuk RTX yang mempunyai subtotal sendiri. Audio memiliki total terpisah.
* **AC-3** Percobaan SR, penerimaan RR, PLI, FIR, NACK dan pembuangan dapat ditelusuri ke peristiwa sumber. RTT dan kedua laju memiliki satuan jelas.
* **AC-4** Salinan dapat dibaca saat pengiriman aktif, tidak berubah setelah dikembalikan, dan tidak memuat rahasia ataupun isi aplikasi.

## Options considered

* **Meniru nama C** memudahkan pencarian silang, tetapi menyamarkan saat kenaikan.
* **Nama sesuai peristiwa dan pemetaan ke C** memperjelas pengamatan, dengan biaya penyesuaian bagi pembaca contoh asal.

## Decision

Gunakan `stats() -> SessionStats` sebagai salinan milik pemanggil, dengan tabel pemetaan berikut. Semua bidang acuan publik tetap dapat ditelusuri. Baca hasil peer secara mandiri melalui 0025 dan 0026.

## Rationale

Saat satu frame menghasilkan sepuluh paket, hanya sebagian paket mungkin sudah lewat UDP. Satu tingkat penghitungan tidak cukup untuk menentukan letak penundaan.

## Feature design

### Kamus nilai

Semua total bertipe `u64` mulai nol saat `create`, monoton dan jenuh pada maksimum. Nilai status bertipe `bool` mulai salah. Atribut hasil yang belum tersedia memakai `None`. Satu salinan diambil pada satu revisi sesi, dengan pasangan penghitung terkait diperbarui sebagai satu kelompok.

| Nama usulan dan padanan C bila berbeda | Sumber dan satuan |
|---|---|
| `ice_connected`, `dtls_connected`, `connected` | Jalur pernah terpilih, proteksi telah diterbitkan dan sesi memiliki izin aktif. Pemasangan konteks internal yang masih menunggu persetujuan belum menerbitkan `dtls_connected`. ICE bisa tetap benar ketika putus. Saat terminal dua status lainnya salah |
| `sctp_connected`, `datachannel_open` | Asosiasi terbentuk dan tujuan balasan tersedia. Kesiapan kirim memerlukan keduanya dan `connected` |
| `negotiated: Option<Negotiated>` | Salinan versi 0003 atau 0021. `video.codec: VideoCodec`, `pt: u8`, `rtx_pt` dan `twcc_ext_id` opsional `u8`, `profile_level_id` opsional `str`, `h265_profile_id` opsional `u8` dan `fmtp: str` dari PT terpilih. Padanan bidang `negotiated_*` video C |
| `audio_enabled`, `audio_stereo`, `audio_pt: Option<u8>` | Hasil 0013, PT setara `negotiated_audio_pt`. Saat mati bersihkan PT dan stereo |
| `frames_queued`, `keyframes_queued` | `frames_sent` dan `keyframes_sent` C. Naik satu setelah seluruh frame dipublikasikan, keyframe juga masuk total frame |
| `video_packets_sent`, `video_bytes_sent` | `packets_sent` dan `bytes_sent`. Video asli ditambah RTX sukses. Byte adalah panjang datagram terlindungi yang diserahkan ke UDP, tanpa header IP dan UDP |
| `rtx_packets_sent`, `rtx_bytes_sent` | `retransmitted_packets_sent` dan `retransmitted_bytes_sent`. Subtotal dari dua bidang video, jangan dijumlahkan kembali |
| `audio_packets_sent`, `audio_bytes_sent` | Sukses audio 0013 dengan satuan byte yang sama. Abaikan paket yang baru masuk antrean |
| `sr_attempts`, `rr_received` | `rtcp_sr_sent` bertambah per SR yang sudah terlindungi dan dicoba ke UDP, termasuk gagal. `rtcp_rr_received` bertambah sekali per datagram RR sah meski RTT tidak berubah |
| `pli_count`, `fir_count`, `nack_count` | Sekali per jenis yang diterima dalam satu datagram kontrol sah menurut 0009. NACK dengan beberapa nomor tetap satu. FIR sama yang ditekan tidak dihitung lagi |
| `slab_drops` | Tambah satu per penolakan kapasitas frame dan satu per slot video yang dibuang karena tekanan atau kegagalan kirim. Pembatalan karena tutup tidak menambahnya. Satuan campuran dipertahankan untuk pembandingan |
| `rtt_ms: Option<f64>` | Sampel STUN aktif pertama lalu RR video relevan, dalam milidetik. Tanpa sampel `None` |
| `available_outgoing_bitrate_bps`, `target_bitrate_bps` | `u32` bit/detik. Nol sebelum jawaban. Keduanya mengambil target akhir 0012 saat keputusan diterapkan |

Kembalikan nilai di `Bound` hingga callback putus terakhir. Setelah `Closed` beri `Closed`. Salinan lama tetap dapat dipakai. Tutup akses ke daftar kunci, kredensial, isi pesan dan frame. Tidak ada pengiriman statistik ke luar. Tidak ada penghitung konfirmasi DataChannel publik yang dapat disimpulkan dari status kanal.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-4 | Ambil salinan sebelum jawaban, sesudah koneksi dengan `mouse` saja, sesudah `input` dan di callback putus. | Salinan lama tetap, kesiapan berbeda pada tiap tahap. Setelah putus ICE bisa benar tetapi balasan tidak siap. |
| AC-2 | Tahan UDP setelah menerima satu keyframe berisi dua paket. Lalu sukseskan dua paket 800 dan 600 byte, satu RTX 802 byte dan audio 120 byte. | Awalnya satu frame dan nol kiriman. Akhirnya video 3 paket dan 2.202 byte, RTX 1 dan 802, audio 1 dan 120. |
| AC-3 | Gagalkan UDP untuk satu SR, terima RR tanpa LSR lalu NACK berisi lima nomor. Tolak satu frame dan buang tiga slot. | Selisih SR 1, RR 1, NACK 1 dan pembuangan 4. RTT lama bertahan. |
| AC-1, AC-3, AC-4 | Baca selama perubahan PT Opus serta batas bitrate. Periksa semua nilai pada salinan setelah sesi selesai. | Setiap pasangan sesuai satu revisi. Total RTX tidak melebihi total video. Tidak ada byte aplikasi atau kunci. |

## Build plan

1. Hubungkan salinan status dan negosiasi ke sesi dari awal hingga callback terakhir. (AC-1, AC-4)
2. Cocokkan perubahan total dengan catatan antrean dan hasil UDP terkendali. (AC-2, AC-3)
3. Uji pembacaan serentak, kegagalan, revisi audio dan perbandingan dengan pengamatan peer. (AC-1, AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa nama yang menjelaskan peristiwa, nilai opsional dan konsistensi kelompok dalam satu revisi. Mengambil salinan memerlukan koordinasi singkat dan penyalinan teks. Statistik penerima W3C menjadi pembanding terpisah untuk penghitung lokal.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [tailrtc_stats_t](../../tailrtc/include/tailrtc.h#L47) · [tailrtc_get_stats](../../tailrtc/src/tailrtc.c#L743) · [Frame masuk](../../tailrtc/src/tailrtc_send.c#L238) · [Percobaan SR](../../tailrtc/src/tailrtc_media.c#L31) · [Total RTX](../../tailrtc/src/tailrtc_media.c#L325) · [Statistik sesi](../../tailrtc/tests/test_session.c#L138) · [Statistik audio](../../tailrtc/tests/session/audio.c#L297)

[W3C WebRTC Statistics](https://www.w3.org/TR/webrtc-stats/) · [RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550)

Terkait dengan [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0010 · Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0026 · Pengukuran kinerja sesi](0026-pengukuran-kinerja-sesi.md).
