# 0021. Renegosiasi dalam sesi aktif

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0021](../scope/0021-renegosiasi-dalam-sesi-aktif.md) · Beta

## Summary

Penawaran baru dapat mengubah audio, arah video dan batas pesan pada sesi yang sudah terhubung. Hasil lama tetap berlaku sampai seluruh jawaban baru dapat diterbitkan bersama.

## Context

Browser dapat mengaktifkan suara setelah video dan input berjalan. Pengirim masih memiliki paket tertunda ketika penawaran kedua tiba. Mencampur PT lama dengan konfigurasi baru dapat membuat penerima salah membaca paket.

## Requirements

Sebagai aplikasi desktop, saya ingin mengaktifkan dan mematikan audio tanpa mengulang koneksi, kehilangan kanal input atau merusak sesi saat penawaran ditolak.

* **AC-1** Opus dapat ditambahkan, dinonaktifkan, diaktifkan kembali, atau diubah PT dan pilihan stereonya. Arah video mengikuti tawaran terbaru.
* **AC-2** Koneksi, identitas video, nomor urut, kanal dan kemampuan bertukar pesan bertahan setelah setiap perubahan yang sah.
* **AC-3** Perubahan MID video, codec, PT video, RTX lama, identitas transport atau atribut yang tidak lagi kompatibel ditolak tanpa mengubah sesi dan versi.
* **AC-4** Batas peer berubah pada asosiasi yang ada. Penawaran baru tidak membuat asosiasi SCTP bila sesi awal tidak memilikinya.
* **AC-5** Kegagalan menyusun jawaban atau penutupan bersamaan tidak menerbitkan keadaan sebagian.

## Options considered

* **Mengubah konfigurasi selama penguraian** membutuhkan sedikit salinan, tetapi pengembalian keadaan sulit bila validasi berikutnya gagal.
* **Menyusun revisi sementara** membutuhkan ruang untuk dua versi, tetapi dapat menerbitkan konfigurasi dan teks sekaligus.

## Decision

Pilih revisi sementara dengan satu titik penerapan pada pemilik I/O. Gunakan batas perubahan `tailrtc_renegotiate_offer` dan validasi kompatibilitas sebelum menaikkan versi.

## Rationale

Menyimpan identitas awal terpisah dari pilihan yang dapat berubah menjaga hasil negosiasi ketiga tetap konsisten. Pemanggil selalu tahu versi terakhir yang diterima.

## Feature design

### Kontrak revisi

`renegotiate(offer: str, local_ips: [IpAddress]) -> Answer` meminjam masukan aplikasi tepercaya sesuai 0003, menghasilkan salinan milik pemanggil dan hanya berlaku saat `Connected`. Satu revisi boleh berjalan. Panggilan bersamaan memberi `Busy`, sebelum siap `WrongState`, ketika menutup `Closed`. Hasil parse gagal mengikuti 0003. Ketidakcocokan identitas memberi `IncompatibleOffer`. Bila penyusunan jawaban gagal setelah validasi, kembalikan `AnswerFailed`. Jangan mengubah keadaan sesi.

| Nilai | Sumber yang menang | Perlakuan |
|---|---|---|
| MID, posisi video, codec, PT, profil, `fmtp`, RTX, ID ekstensi dan umpan balik | Pilihan awal | Periksa pemetaan yang sama pada tawaran baru. Pertahankan profil dan fitur lama bila masih ditawarkan. Abaikan pilihan baru yang tidak dipakai. Tolak penghapusan dukungan wajib atau perubahan pemetaan aktif |
| ICE, sidik peer, peran DTLS, SSRC, soket, kredensial dan aturan alamat | Transport aktif | Tidak ada restart. `actpass` dapat diterima jika peran tetap cocok. Identitas atau kredensial baru gagal. IP lokal disaring 0018 |
| Opus dan arah video | Bagian baru melalui 0003 dan 0013 | Tambah audio pada posisi baru atau aktifkan MID yang ada. Saat mati kosongkan PT dan stereo. Hentikan kiriman pada arah yang tidak diizinkan |
| DataChannel | Asosiasi awal, MID dan port SCTP yang sama | Gunakan batas 0016 yang dihitung dari tawaran baru. Jika awal tanpa asosiasi, jawab bagian baru dengan port nol. Penghapusan atau penggantian asosiasi aktif berada di luar kontrak dan ditolak |
| `Answer.sdp` dan `negotiated` | ID sesi lokal tetap dan versi sukses sebelumnya ditambah satu | Publikasikan keputusan, versi, statistik dan teks serentak. Tidak ada callback `Connected` kedua |

### Paket yang sudah menunggu

Saat menerapkan revisi, periksa ulang sesi dan versi dasar. Jika tutup lebih dulu, batalkan revisi. Sebelum menerima kiriman baru, buang slot audio dengan konfigurasi yang diganti. Jangan mengirim ulang audio berlabel PT baru. Bila video dinonaktifkan, lepaskan video tertunda dan tahan RTX. Saat video aktif lagi, minta keyframe melalui 0009. Pertahankan urutan dan konteks proteksi.

Untuk penurunan batas pesan, periksa deskripsi dan pesan keluar yang belum diakui. Jika ada yang melebihi batas baru, kembalikan `Busy` tanpa perubahan. Pemanggil dapat mengulang setelah pesan selesai. Pesan yang telah disetujui tidak boleh dipotong. Kegagalan signaling eksternal setelah jawaban sukses ditangani aplikasi, termasuk menutup sesi bila kedua sisi tidak dapat diselaraskan.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Mulai dengan PT video 104 dan `input`. Tambah Opus 111 stereo, ganti ke 109 mono, matikan lalu aktifkan lagi. | Peer membaca PT dan byte audio sesuai revisi. Uji gambar dan pesan dua arah baru setiap tahap pada port yang sama. |
| AC-1, AC-2 | Ubah video menjadi `inactive` saat masih ada paket tertunda, kemudian kembalikan ke `recvonly`. | Tidak ada video baru selama jeda. Kanal berfungsi dan video pulih tanpa koneksi kedua. |
| AC-3, AC-5 | Ubah MID, PT video, codec, RTX lama atau kredensial satu per satu. Paksa kegagalan serialisasi. | Versi dan statistik negosiasi tetap. Kiriman lama masih dapat dilanjutkan. Saat tutup menang, revisi tidak terbit. |
| AC-4 | Turunkan batas ke 1.024 ketika pesan 2.048 byte tertunda. Ulangi setelah dikonfirmasi. Uji bagian aplikasi baru pada sesi video saja. | `Busy` lalu sukses. Pesan 1.025 byte berikutnya `TooLarge`. Bagian baru ditolak tanpa mengaktifkan SCTP. |

## Build plan

1. Hubungkan revisi Opus dan arah video ke paket aktual serta ping dua arah setiap tahap. (AC-1, AC-2)
2. Uji penolakan dan kegagalan publikasi sambil melanjutkan sesi lama. (AC-3, AC-5)
3. Terapkan batas pesan dan balapkan revisi dengan kiriman serta penutupan. (AC-4, AC-5)

## Consequences

**Perbedaan dari C** mencakup kenaikan versi hanya setelah sukses, pemeriksaan ketat terhadap atribut yang dibekukan dan `Busy` untuk pesan besar yang belum selesai. Acuan menaikkan versi sebelum serialisasi dan menyalin beberapa pilihan lama. Kontrak ini membutuhkan koordinasi tambahan untuk mencegah dua sisi memakai pemetaan berbeda.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [tailrtc_renegotiate_offer](../../tailrtc/src/tailrtc.c#L664) · [Pemeriksaan identitas video](../../tailrtc/src/tailrtc.c#L688) · [Pesan sebelum perubahan](../../tailrtc/tests/session/audio.c#L140) · [Aktivasi Opus](../../tailrtc/tests/session/audio.c#L219) · [Penonaktifan Opus](../../tailrtc/tests/session/audio.c#L335)

[RFC 3264](https://datatracker.ietf.org/doc/html/rfc3264) · [RFC 9143](https://datatracker.ietf.org/doc/html/rfc9143) · [RFC 8841](https://datatracker.ietf.org/doc/html/rfc8841) · [RFC 8842](https://datatracker.ietf.org/doc/html/rfc8842)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0016 · Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
