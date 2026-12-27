# 0013. Pengiriman Opus

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0013](../scope/0013-pengiriman-opus.md) · Beta

## Summary

Satu paket Opus terenkode menjadi satu paket audio RTP. Audio memiliki antrean dan nomor urut sendiri agar pengaturan laju video tidak menahan suara.

## Context

Teks `opus/48000/2` mengidentifikasi format RTP. Arah media menentukan izin pengiriman. Atribut stereo memengaruhi pilihan encoder. Ketiga informasi tersebut perlu dibaca terpisah.

## Requirements

Sebagai pemasok audio, saya ingin mengetahui kapan Opus dapat dikirim dan kapan saya perlu melewatkan satu sampel agar suara tetap mengikuti gambar.

* **AC-1** Sesi menerima Opus yang cocok bila peer dapat menerima audio. Tidak adanya audio, codec lain atau arah tidak sesuai mempertahankan video.
* **AC-2** Paket berukuran 1 sampai 1.200 byte diterima dengan timestamp 48 kHz dari pemanggil. Paket di luar batas dan antrean penuh memberi kegagalan berbeda.
* **AC-3** Peer dapat membuka audio dengan PT, SSRC, waktu dan muatan yang benar ketika anggaran video negatif.
* **AC-4** Setiap percobaan UDP melepaskan slot audio. Hanya sukses menambah penghitung dan waktu audio terakhir.

## Options considered

* **Berbagi antrean video** memakai satu penjadwal, tetapi paket audio dapat menunggu seluruh frame besar.
* **Antrean prioritas pendek** seperti `tailrtc_drain_audio_ring` menghindari penantian itu dengan kemungkinan kehilangan saat soket menolak data.

## Decision

Pilih antrean khusus 64 paket dalam urutan masuk. Layani sebelum video dan di luar anggaran video. Satu slot memiliki salinan `opus`, `timestamp_48khz` dan versi konfigurasi audio.

## Rationale

Paket yang sudah tertinggal dapat menunda suara baru. Melepas slot setelah percobaan membatasi tunggakan dan membuat titik keberhasilan dapat diuji di soket.

## Feature design

### Negosiasi dan pemanggilan

| Sumber nilai | Hasil yang dapat dibaca aplikasi |
|---|---|
| Bagian audio pertama aktif, PT `opus/48000/2` dan arah `recvonly` atau `sendrecv` | `audio_enabled = true`, `audio_pt = Some(pt)`. Jika beberapa PT cocok gunakan `rtpmap` Opus cocok pertama yang terdaftar pada baris media |
| `stereo=1` atau `sprop-stereo=1` pada PT terpilih | `audio_stereo = true` mengikuti acuan. Ini petunjuk konfigurasi aplikasi. Arti arah kedua parameter tetap dibedakan saat menyusun SDP sesuai RFC 7587 |
| Audio tidak tersedia atau mati | `audio_enabled = false`, `audio_pt = None`, `audio_stereo = false`. Jawaban mengikuti 0003 |
| `send_audio(opus: [u8], timestamp_48khz: u32)` | `()` bila salinan lengkap masuk. `InvalidAudio` bila kosong, `TooLarge` bila melebihi 1.200, `NotReady` sebelum terhubung, `Disabled` bila tidak diizinkan, `QueueFull` bila 64 slot terisi |

Pertahankan parameter format yang didukung. Seperti `format_opus_fmtp` pada acuan, gunakan `minptime=10;useinbandfec=1;stereo=1;sprop-stereo=1` bila tidak ada parameter. Jika ada parameter, pertahankan `stereo` pertama atau isi 1 bila absen, dan tulis `sprop-stereo=1` satu kali. Nilai publik `audio_stereo` selalu berasal dari penawaran yang berlaku untuk bagian ini.

Aplikasi menjamin isi merupakan satu paket Opus yang sah. Panjang diukur dalam byte, waktu menunjukkan sampel pertama dari paket. Dua paket berdurasi 20 ms berjarak 960 tick. Pengirim tidak mengubah timestamp, melakukan encoding atau memecah paket.

### Dari antrean ke penerima

Pada setiap putaran ambil batas akhir antrean saat itu. Saat audio mati atau versinya tak sesuai, lepaskan slot lama tanpa kirim. Untuk slot sah, gunakan header RTP dasar 12 byte dengan PT aktif, SSRC audio dari sesi, urutan `u16` tersendiri dan marker pada awal sumber. Proteksi SRTP mengikuti 0005. Setelah mencoba UDP, lepaskan slot walaupun sibuk. Bila sukses, catat panjang terlindungi, waktu monoton, oktet muatan dan timestamp terakhir untuk 0009 dan 0014. Audio tidak masuk riwayat RTX video.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Tawarkan `opus/48000/2` PT 111 tanpa stereo lalu dengan `stereo=1`. Ulangi dengan `sendonly` dan codec tak didukung. | Dua hasil pertama berbeda pada stereo. Dua berikutnya tidak menerima kiriman audio. Video tetap tampil. |
| AC-2 | Uji 0, 1, 1.200, 1.201 byte pada batas API dan panggilan ke 65 saat konsumen berhenti. | Hanya ukuran 1 dan 1.200 lolos validasi ukuran. Antrean penuh mempertahankan semua isi sebelumnya. |
| AC-3 | Tahan pacer video dan kirim dua paket Opus sah dengan waktu 48.000 dan 48.960. | Peer membuka PT 111, SSRC audio sama, waktu dan byte sesuai, tanpa menunggu anggaran video. |
| AC-4 | Paksa UDP gagal pada paket pertama dan berhasil pada kedua. | Dua slot bebas, satu sukses dan hanya paket kedua terbaca peer. |

## Build plan

1. Hubungkan satu tawaran Opus dan baca paket pertama di peer. (AC-1, AC-3)
2. Uji ukuran dan siklus slot pada kondisi jenuh dan gagal. (AC-2, AC-4)
3. Ulangi saat video tertahan serta saat audio dinonaktifkan. (AC-1, AC-3)

## Consequences

**Perbedaan dari C** berupa `NotReady` dan `Disabled` ketika paket tidak masuk antrean. C dapat mengembalikan nol juga pada kondisi itu. Audio mendapat kesempatan lebih awal tetapi masih dapat hilang karena memakai soket bersama.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [format_opus_fmtp](../../tailrtc/src/sdp_answer.c#L60) · [Pemilihan Opus](../../tailrtc/src/sdp.c#L693) · [tailrtc_send_audio_packet](../../tailrtc/src/tailrtc_send.c#L33) · [tailrtc_drain_audio_ring](../../tailrtc/src/tailrtc_media.c#L408) · [Arah dan stereo](../../tailrtc/tests/test_sdp.c#L637) · [Penerimaan Opus](../../tailrtc/tests/session/audio.c#L253)

[RFC 7587](https://datatracker.ietf.org/doc/html/rfc7587) · [RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0014 · Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md).
