# 0003. Jawaban SDP untuk beberapa bagian media

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0003](../scope/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · Beta

## Summary

Jawaban mempertahankan urutan bagian media dan menyaring daftar identitas grup secara terpisah. Hasil pilihan yang sama mengendalikan kiriman, sehingga paket pertama sesuai dengan jawaban.

## Context

Sebuah penawaran SDP dapat memuat beberapa bagian `m=` sejenis. MID adalah nama satu bagian. BUNDLE menyatukan beberapa MID pada satu transport. Urutan grup dapat berbeda dari urutan baris.

Port nol dapat menandakan penolakan atau keharusan memakai grup. Salah membacanya bisa menghilangkan audio yang sebenarnya ditawarkan.

## Requirements

Sebagai pemanggil `answer`, saya ingin mengetahui persis bagian mana yang dapat saya kirimi media setelah browser memasang jawaban.

* **AC-1** Jumlah dan posisi bagian jawaban sama dengan penawaran. Bagian yang ditolak memakai port nol, mempertahankan MID asal bila ada dan keluar dari grup.
* **AC-2** MID yang diterima mengikuti urutan BUNDLE. Bagian `bundle-only` berport nol di dalam grup bisa diterima.
* **AC-3** Arah, PT, ekstensi dan umpan balik hanya berasal dari bagian terpilih dan atribut sesi yang berlaku.
* **AC-4** Tawaran tanpa video cocok, dengan identitas ambigu atau transport wajib yang tidak lengkap gagal tanpa jawaban parsial.

## Options considered

* **Menyusun jawaban saat membaca baris** membutuhkan sedikit penyimpanan, tetapi atribut setelah baris media dapat mengubah penerimaan.
* **Dua lintasan seperti parser TailRTC** menyimpan susunan sementara dan memudahkan validasi hubungan MID dengan grup.

## Decision

Pilih dua lintasan dan satu `Negotiated` yang tidak berubah selama satu versi SDP. Susun teks dari keputusan tersebut sebelum menerbitkannya ke sesi.

## Rationale

Pada `bundle_order_offer`, audio berada di posisi pertama sementara video memimpin grup. Satu urutan untuk keduanya akan mengubah bagian yang dianggap sebagai pemilik transport.

## Feature design

### Dari teks ke keputusan

`answer(offer: str, local_ips: [IpAddress])` hanya berlaku di `Bound`. `renegotiate` memakai parser yang sama dengan pembatasan 0021. Hanya aplikasi yang memasok SDP lewat signaling tepercaya.

1. Baca LF atau CRLF. Tolak karakter kontrol tersisip, baris melebihi 1.023 byte, port di luar `0..65535`, lebih dari delapan bagian, MID ganda atau MID lebih dari 31 byte sebagai `InvalidOffer`. Simpan indeks, jenis, protokol, format, MID, port, `bundle-only` dan arah. Arah bagian mengalahkan arah sesi, bawaan `sendrecv`.
2. Ambil bagian aktif pertama per jenis. Aktif berarti port positif atau port nol dengan `bundle-only` dan MID anggota grup. Untuk RTP, profil transport yang didukung adalah `UDP/TLS/RTP/SAVPF`. Singkirkan bagian dengan profil lain dari pemilihan dan jawab bagian tersebut dengan port nol. Pilih video dengan format yang cocok menurut 0007 dan 0008, audio menurut 0013, aplikasi `UDP/DTLS/SCTP webrtc-datachannel` menurut 0015. Bagian tambahan ditolak. Kegagalan memilih video menghasilkan `NoVideo`.
3. Ambil kredensial ICE, sidik SHA-256 dan `setup` efektif dari sesi dan transport terpilih. Tolak konflik identitas pada satu transport. RTP yang diterima perlu `rtcp-mux`. Maksimum 16 kandidat remote diproses menurut 0018. Tanpa IP lokal yang bisa diumumkan hasilnya `NoAddress`.
4. Kaitkan `rtpmap` dan `fmtp` dengan PT yang tercantum di bagian itu. Gabungkan `rtcp-fb:*` dengan umpan balik PT terpilih. Pasangkan RTX melalui `apt`. Hanya tawarkan NACK umum bersama RTX, sementara `nack pli` dan `ccm fir` berdiri sendiri. Ambil ID ekstensi untuk arah kirim lokal dalam rentang 1 sampai 14. Tolak dua arti untuk ID yang sama. Bedakan ID TWCC dari izin `transport-cc`.

### Hasil per bagian

| Tawaran | Jawaban | Nilai yang dipakai pengirim |
|---|---|---|
| Video atau Opus cocok, `recvonly` atau `sendrecv` | `sendonly`, PT pilihan, alamat dan port lokal | `enabled = true` dan SSRC sesi untuk media itu |
| Video atau Opus cocok, `sendonly` atau `inactive` | `inactive`, tetap tercantum | `enabled = false` |
| Aplikasi diterima | MID, port SCTP dan batas penerimaan lokal | Satu asosiasi dengan batas kirim dari peer |
| Bagian tak didukung atau ditolak | Jenis, protokol dan format pertama asal, port nol | Tidak menghasilkan pengirim |

Bila grup ditawarkan dan diterima, keluarkan satu grup dengan MID yang diterima dalam urutan grup tawaran. Untuk satu video tanpa grup, pertahankan MID yang ada atau gunakan `0` bila tidak ada. Bila ada beberapa bagian, setiap anggota grup yang dipilih memerlukan MID unik yang tercantum di tawaran. Tolak tawaran dengan referensi grup ambigu atau MID grup yang tidak ditemukan. Hanya satukan anggota grup yang ditawarkan. Jika video di luar grup, gunakan video sendiri dan tolak bagian tambahan yang memerlukan transport lain. Tulis kandidat sekali pada pemilik transport, akhiri baris dengan CRLF. Gunakan ID sesi lokal acak positif 63 bit dari `create` yang tetap selama sesi dan versi awal 2. Atribut privat dari bagian lain tidak ikut tersalin. Jika serialisasi gagal, kembalikan `AnswerFailed` tanpa hasil parsial sesuai 0006.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Tawarkan audio `a` berport nol dengan `bundle-only` lalu video `v` berport positif, grup `v a`. | Audio tetap di posisi pertama dan aktif, grup tetap `v a`. Kandidat hanya satu set. Browser menerima jawaban. |
| AC-1, AC-3 | Hilangkan `bundle-only` dan tambahkan video kedua dengan PT dan ekstensi berbeda. | Audio dan video kedua berport nol. RTP menggunakan PT dan ID video pertama. |
| AC-3, AC-4 | Balik arah video menjadi `sendonly`. Ulangi dengan MID ganda, sembilan bagian dan tanpa kredensial. | Pada kasus pertama video `inactive` dan `send_video` gagal `Disabled` setelah terhubung. Sisanya `InvalidOffer` tanpa perubahan sesi. |
| AC-4 | Tawarkan hanya audio, lalu hanya video H.264 mode 0. | Kedua tawaran menghasilkan `NoVideo`. Tawaran valid berikutnya masih bisa dijawab. |
| AC-3, AC-4 | Tawarkan H.264 mode 1 hanya lewat `RTP/AVP` dengan atribut ICE lengkap. | `NoVideo`, tanpa jawaban aktif atau kiriman RTP terbuka. |

## Build plan

1. Pasangkan parser dan pembentuk jawaban untuk contoh urutan grup terbalik. (AC-1, AC-2)
2. Terapkan pilihan pada paket RTP pertama dan cocokkan dengan deskripsi yang dibaca browser. (AC-3)
3. Uji penolakan per bagian, batas parser dan pengulangan setelah gagal. (AC-1, AC-4)

## Consequences

**Perbedaan dari C** mencakup ID sesi acak, penolakan eksplisit terhadap pemotongan baris atau bagian, validasi profil transport dan pembatasan grup ke anggota yang ditawarkan. Ini menghindari identitas ambigu dan transport tambahan, dengan biaya menolak sebagian masukan longgar yang dapat diproses acuan. Jawaban tidak menjanjikan penambahan kandidat susulan.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [tailrtc_sdp_parse_offer_ex](../../tailrtc/src/sdp.c#L319) · [tailrtc_sdp_generate_answer](../../tailrtc/src/sdp_answer.c#L235) · [bundle_order_offer](../../tailrtc/tests/test_sdp.c#L597)

[RFC 3264](https://datatracker.ietf.org/doc/html/rfc3264) · [RFC 9143](https://datatracker.ietf.org/doc/html/rfc9143) · [RFC 5761](https://datatracker.ietf.org/doc/html/rfc5761) · [RFC 8841](https://datatracker.ietf.org/doc/html/rfc8841) · [RFC 9429](https://datatracker.ietf.org/doc/html/rfc9429)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0007 · Pengiriman H.264](0007-pengiriman-h264.md) · [0008 · Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md).
