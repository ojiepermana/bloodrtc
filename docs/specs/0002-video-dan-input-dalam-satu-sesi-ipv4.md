# 0002. Video dan input dalam satu sesi IPv4

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0002](../scope/0002-video-dan-input-dalam-satu-sesi-ipv4.md) · Beta

## Summary

Satu sesi mengirim gambar H.264 ke browser dan mengembalikan input melalui port UDP yang sama. Aplikasi bisa membedakan jawaban yang selesai, transport yang aman, dan kanal yang siap untuk balasan.

## Context

Demo 0001 hanya menghitung bagian header. Pembuktian pertama perlu melewati jaringan IPv4 di loopback dan LAN, termasuk satu frame yang dapat didekode oleh browser.

Browser membuat penawaran. Aplikasi memiliki jalur signaling tepercaya, memilih IP lokal, menyediakan frame terenkode, dan memutuskan tindakan apa yang diizinkan pada desktop.

## Requirements

Sebagai pengembang desktop, saya ingin melihat satu gambar berubah dan mengenali balasan atas satu input agar tahu kedua arah sesi bekerja.

* **AC-1** Satu sesi mengikat satu port UDP lokal dan menghasilkan satu jawaban dengan alamat itu, video H.264 mode 1 serta bagian aplikasi bila ditawarkan.
* **AC-2** Sebelum alamat dan identitas peer terverifikasi, seluruh kiriman aplikasi ditolak dan tidak ada byte aplikasi keluar.
* **AC-3** Setelah terhubung, browser menampilkan dua gambar berbeda sesuai urutan. Sesi video saja juga dapat berjalan.
* **AC-4** Pada kanal `input`, satu pesan masuk menghasilkan satu pemberitahuan dan balasan aplikasi dapat dibaca utuh di browser.
* **AC-5** Setelah penutupan selesai, port yang sama bisa diikat ulang tanpa aktivitas sesi lama.

## Options considered

* **Satu sesi dengan status per jalur** memperlihatkan kapan video dapat mulai. Aplikasi harus memeriksa kesiapan kanal secara terpisah.
* **Menunggu seluruh jalur siap** menyederhanakan pemanggil, tetapi kanal yang tidak dibuka bisa menahan video tanpa batas.

## Decision

Gunakan satu `Session` per peer dengan satu pemilik I/O. Mulai dari jalur lengkap IPv4 di `run_session_scenario` dan pertukaran pesan di `session/audio.c`. Terapkan pemeriksaan keamanan 0004 dan 0005 sejak sesi pertama.

## Rationale

Satu port menyatukan tujuan ICE, hubungan DTLS dan pengiriman media. Kanal bisa dibuka jauh setelah frame pertama. Memisahkan status membuat penundaan itu terlihat dan menjaga audio serta data tetap opsional.

## Feature design

### Permukaan publik dan asal nilai

| Operasi usulan | Masukan dan pemilik | Hasil dan sumber | Kegagalan utama |
|---|---|---|---|
| `create` | `Config` dan penerima peristiwa milik aplikasi | `Session` memiliki soket, kredensial baru, sertifikat sementara dan identitas sumber RTP (SSRC) yang unik dalam sesi | `InvalidConfig`, `Io`, `Protection` |
| `local_port` | Sesi hidup | `u16` dari soket setelah bind, lebih dari nol | `Closed` |
| `answer` | `offer: str` dan `local_ips: [IpAddress]` dipinjam | `Answer` memiliki `sdp: str` dan `negotiated: Negotiated` dari pilihan 0003 | `InvalidOffer`, `NoVideo`, `NoAddress`, `WrongState`, `AnswerFailed`, `Protection`, `Io` |
| `send_video` | `VideoFrame` dipinjam, data disalin atau dipaketkan selama panggilan | `u32` jumlah paket diterima antrean | `NotReady`, `Disabled`, `InvalidFrame`, `CodecMismatch`, `FrameTooLarge`, `QueueFull` |
| `send_text` | `str` dipinjam dan disalin | `()` setelah pesan masuk antrean pada kanal terpilih | `NotReady`, `TooLarge`, `QueueFull` |
| `close` | Pemilik sesi atau callback aktif | `CloseResult` menurut 0006 | Permintaan berulang aman |

`Config` memuat preferensi codec, Main10, MTU video, batas bitrate dan `tailscale_only`. Nilai awal adalah H.264, Main10 mati, 1.200 byte, 300.000 hingga 25.000.000 bit/detik dan mode biasa. Penerima peristiwa opsional mengikuti daftar di indeks. Sesi menyimpan salinan konfigurasi. Aplikasi boleh menggunakan kembali buffer masukan segera setelah panggilan kembali.

### Urutan yang dapat diamati

1. `Bound` menerima satu `answer`. Hasil negosiasi memuat PT (jenis muatan), profil, arah video, serta ada tidaknya audio dan SCTP. Aplikasi meneruskan teks jawaban utuh ke browser.
2. `Checking` memeriksa alamat melalui STUN. `Securing` menjalankan DTLS 1.2, mencocokkan sidik sertifikat dan menyiapkan `SRTP_AES128_CM_SHA1_80`. Port membedakan STUN, DTLS dan kontrol media (RTCP). Datagram tak dikenal dan media masuk diabaikan.
3. `Connected` mengizinkan SRTP video bila arah sesuai. SCTP di dalam DTLS kemudian dapat menerima pembukaan kanal. `ChannelOpened(label)` dan `Message(bytes)` adalah peristiwa terpisah. Data callback hanya dipinjam selama pemanggilan.
4. Saat izin berakhir atau aplikasi menutup sesi, pengiriman berhenti sesuai 0006. Identitas transport tidak memberi hak menjalankan perintah desktop.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-3 | Beri penawaran `recvonly` dengan PT 96 dan `rtcp-mux`. Kirim gambar A lalu B pada waktu 90.000 dan 93.000. Ulangi tanpa bagian aplikasi. | Jawaban memuat PT 96 dan port lokal. Browser menampilkan A lalu B pada kedua varian. |
| AC-2, AC-4 | Kirim sebelum STUN, setelah DTLS tetapi sebelum OPEN, lalu setelah OPEN `input`. Kirim `ping:17` dari browser. | Kiriman dini menghasilkan `NotReady`. Aplikasi menerima byte sekali dan browser membaca `pong:17` setelah aplikasi membalas. |
| AC-2, AC-5 | Ulangi dengan sidik salah, lalu tutup. Uji juga sesi berhasil sampai tutup. | Sesi salah identitas tidak pernah menerbitkan `Connected`. Bind ulang port berhasil pada keduanya. |

## Build plan

1. Hubungkan satu penawaran IPv4 ke penerima browser lewat transport terlindungi dan tampilkan dua gambar. (AC-1, AC-2, AC-3)
2. Tambahkan pertukaran pesan melalui kanal yang dibuat browser pada sesi itu. (AC-4)
3. Ulangi di LAN, tanpa kanal, dengan identitas salah serta dengan pemeriksaan port setelah tutup. (AC-2, AC-3, AC-5)

## Consequences

Aplikasi dapat memulai encoder sesuai hasil negosiasi. Ia perlu menangani kegagalan sesudah menerima jawaban. **Perbedaan dari C** berupa hasil milik pemanggil dan kegagalan bertipe untuk kiriman dini. Nilai nol dari beberapa jalur C berpotensi disalahartikan sebagai sukses.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [tailrtc_config_t](../../tailrtc/include/tailrtc.h#L18) · [tailrtc_handle_offer](../../tailrtc/src/tailrtc.c#L505) · [run_session_scenario](../../tailrtc/tests/test_session.c#L3) · [Pertukaran pesan](../../tailrtc/tests/session/audio.c#L140)

[RFC 5761](https://datatracker.ietf.org/doc/html/rfc5761) · [RFC 7983](https://datatracker.ietf.org/doc/html/rfc7983) · [RFC 8827](https://datatracker.ietf.org/doc/html/rfc8827) · [RFC 8831](https://datatracker.ietf.org/doc/html/rfc8831)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0007 · Pengiriman H.264](0007-pengiriman-h264.md) · [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0025 · Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md).
