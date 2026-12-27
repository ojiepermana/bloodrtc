# 0006. Penutupan dan kegagalan sesi

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0006](../scope/0006-penutupan-dan-kegagalan-sesi.md) · Beta

## Summary

Penutupan dari luar menunggu pelepasan sumber daya. Penutupan dari callback menunda pelepasan sampai callback kembali. Aplikasi dapat membedakan tahap gagal dan mengetahui kapan port aman dipakai lagi.

## Context

Sebuah jawaban bisa selesai disusun sebelum pekerjaan jaringan berhasil dimulai. Callback juga dapat meminta berhenti ketika mesin masih memegang data pemanggil.

## Requirements

Sebagai pemilik sesi, saya ingin menutup dari setiap callback atau dari luar tanpa menunggu diri sendiri dan tanpa pemakaian data aplikasi sesudah tutup.

* **AC-1** Kesalahan pembuatan tidak meninggalkan soket. Kegagalan validasi sebelum aktivasi masih mengizinkan koreksi.
* **AC-2** `Connected` terbit paling banyak sekali, setelah 0005. Putus pada sesi yang sudah dimulai memberi satu `Disconnected(reason)` meski belum sempat terhubung.
* **AC-3** `close` aman diulang dan aman dipanggil dari callback, termasuk pemberitahuan target awal atau putus.
* **AC-4** Setelah penyelesaian tutup, port bisa diikat ulang. Tidak ada callback tertinggal atau pengiriman lanjutan.

## Options considered

* **Menunggu sinkron di semua pemanggil** memberi hasil sederhana, tetapi callback dapat menunggu selesainya dirinya sendiri.
* **Dua hasil penutupan** mengikuti pelepasan tertunda TailRTC dan mengharuskan aplikasi membedakan permintaan dari penyelesaian.

## Decision

Pisahkan `close() -> CloseResult` menjadi `Complete` atau `Deferred`. Satu pemilik I/O menyelesaikan penutupan dan menahan penerima callback sampai peristiwa terakhir selesai.

## Rationale

Jalur `destroy_deferred` pada acuan dan tes bind ulang menunjukkan dua momen berbeda. Memisahkannya mencegah penantian melingkar saat pemanggil luar menutup bersamaan.

## Feature design

### Transisi dan kegagalan

| Asal dan pemicu | Hasil | Hak pemanggil |
|---|---|---|
| `create` gagal saat bind, identitas atau sarana bangun | `Io` atau `Protection`, tidak ada objek | Buat ulang, tanpa callback |
| `Bound` dan validasi `answer` gagal | Tetap `Bound`, port sama, keputusan sementara dibuang | Perbaiki tawaran atau tutup |
| Penyusunan teks SDP awal gagal | `AnswerFailed`, lepaskan hasil sementara, kembali ke `Bound` | Ulangi `answer` atau tutup |
| Persiapan proteksi gagal atau jawaban tersusun tetapi I/O gagal dimulai | `answer` gagal `Io` tanpa teks, atau `Protection` bila inisialisasi proteksi gagal setelah validasi. Sesi ditutup dan sumber daya dilepas | Buat ulang, tidak ada pemberitahuan sesi aktif |
| Jawaban berhasil | `Checking → Securing → Connected` bila siap | `answer` kedua gagal `WrongState`. `TargetBitrate` dapat mendahului callback `Connected` |
| Kegagalan fatal setelah mulai | `Closing`, simpan sebab pertama dari transport atau I/O | Satu `Disconnected(reason)`, tanpa `Connected` susulan |
| `close` lokal pada sesi yang dimulai | `Closing` dengan `LocalClose` bila belum ada sebab | Beri satu `Disconnected` sebagai callback terakhir. Tutup dari `Bound` tidak menerbitkan peristiwa |
| Pelepasan sumber daya selesai | `Closed` | `close` memberi `Complete`. Operasi lain gagal `Closed` |

Alasan terminal bertipe `DisconnectReason`. Gunakan `LocalClose` untuk penutupan aplikasi, `PeerClosed` untuk pemberitahuan penutupan DTLS sah, `ConsentRevoked` atau `ConsentExpired` dari 0004, `IdentityMismatch`, `HandshakeTimeout` atau `Protection` dari 0005, serta `Io` untuk kegagalan permanen transport. Penutupan SCTP saja mengikuti 0015.

### Umur objek

* Setiap panggilan aktif memegang referensi sah. Sesudah permintaan tutup pertama, cegah penerimaan kiriman baru, bangunkan penantian, batalkan timer dan lepaskan antrean tanpa menunggu konfirmasi peer. Pengiriman yang telah diterima sistem operasi tidak dapat ditarik kembali.
* Callback berurutan, tanpa kunci yang diperlukan `close`, `stats` atau kiriman. Di dalam callback, `close` menghasilkan `Deferred` seketika. Setelah callback kembali, hentikan peristiwa biasa dan selesaikan peristiwa terminal jika belum dikirim. Tidak ada pemanggilan bersarang. Jika callback putus menutup lagi, jangan terbitkan putus kedua.
* Setelah I/O dimulai, hanya pemilik I/O yang melakukan pelepasan. Sebelum itu pemanggil pertama yang menandai `Closing` bertanggung jawab atas pelepasan. Pemanggil `close` yang menunggu tidak dihitung sebagai pengguna sumber daya. Pemanggil luar menunggu semua panggilan aktif lain yang memakai sumber daya dan callback selesai, termasuk ketika callback sudah meminta tutup. Sesudahnya lepas SCTP, konteks proteksi, soket, mekanisme bangun dan penerima callback sekali. Transisi ke `Closed` membangunkan seluruh penunggu sekaligus. Pemanggil luar dapat memanggil `close` lagi untuk menunggu hasil akhir. Objek pengendali tetap dapat mengenali `Closed`.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Paksa kegagalan sesudah bind, sesudah pembuatan jawaban sebelum I/O, dan validasi SDP gagal. | Dua kegagalan sumber daya membebaskan port. Kasus SDP bisa dijawab lagi pada port sama. |
| AC-2, AC-3 | Tutup dari `TargetBitrate` awal, `Connected`, `Message` dan `Disconnected` pada percobaan terpisah. | Semua menghasilkan `Deferred`. Tidak ada callback biasa setelah permintaan, tepat satu putus per sesi dimulai. |
| AC-2, AC-4 | Balapkan 403, kegagalan I/O dan dua pemanggil luar saat callback tertahan. | Sebab pertama menang. Pemanggil luar selesai setelah callback kembali. Bind port sama berhasil dan penghitung callback tidak bertambah. |
| AC-3, AC-4 | Tutup dua kali sebelum `answer`. | Keduanya `Complete`, nol callback dan hanya satu pelepasan. |
| AC-1, AC-2 | Gagalkan penyusunan teks, ulangi `answer` sampai terhubung lalu terima pemberitahuan penutupan DTLS sah dari peer. | Percobaan awal gagal `AnswerFailed` tanpa callback. Setelah jawaban berhasil hanya ada satu `Connected` dan satu `Disconnected(PeerClosed)`. |

## Build plan

1. Periksa pembuatan, pembacaan port, penutupan normal dan bind ulang. (AC-1, AC-4)
2. Perluas ke semua callback dan kegagalan setelah jawaban. (AC-2, AC-3)
3. Sisipkan kegagalan awal dan balapan penutupan dengan pekerjaan jaringan. (AC-1, AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa hasil tutup eksplisit, alasan putus dan publikasi jawaban setelah I/O berhasil. Aplikasi bisa memeriksa penyelesaian dengan pasti, tetapi callback yang tidak pernah kembali akan menahan pemanggil luar. Dokumentasi pemanggil perlu menyatakan batas itu.

## References

[Plan 6](../plan/06-risiko.md) · [tailrtc_free_resources](../../tailrtc/src/tailrtc.c#L153) · [tailrtc_destroy](../../tailrtc/src/tailrtc.c#L374) · [notify_disconnected_once](../../tailrtc/src/tailrtc_transport.c#L272) · [Penutupan dari callback](../../tailrtc/tests/test_session.c#L249)

[RFC 8825](https://datatracker.ietf.org/doc/html/rfc8825)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
