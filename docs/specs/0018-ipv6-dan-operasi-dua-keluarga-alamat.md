# 0018. IPv6 dan operasi dua keluarga alamat

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0018](../scope/0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · Beta

## Summary

Satu sesi menerima IPv4 dan IPv6 pada port lokal yang sama bila sistem mendukung keduanya. Jawaban hanya mengumumkan alamat lokal yang dapat dipakai oleh soket terikat.

## Context

Representasi dari soket dan teks SDP untuk satu alamat bisa berbeda. Perbedaan tersebut penting ketika mencocokkan transaksi, menghapus duplikat dan menentukan kelayakan migrasi.

## Requirements

Sebagai aplikasi desktop, saya ingin memasok beberapa IP lokal tanpa membuat sesi kedua untuk keluarga alamat lain.

* **AC-1** Pada sistem dua keluarga alamat, peer IPv4 dan IPv6 dapat mencapai sesi melalui kandidat yang sesuai pada satu port.
* **AC-2** IPv4 dan bentuk IPv4 terpetakan dengan port sama menghasilkan satu identitas. Port berbeda tetap dibedakan.
* **AC-3** Pada sistem IPv4 saja, jawaban tidak memuat kandidat IPv6. Ketiadaan alamat lokal yang dapat digunakan menghasilkan `NoAddress`.
* **AC-4** Kandidat remote yang tidak dapat dipakai tidak menjadi tujuan pemeriksaan. Tidak ada resolusi nama atau operasi penambahan kandidat belakangan.

## Options considered

* **Soket terpisah per keluarga** dapat dipilih pada sistem tertentu tetapi memerlukan koordinasi port dan sumber balasan.
* **Soket IPv6 dua keluarga lalu cadangan IPv4** mengikuti `tailrtc_create`, dengan konsekuensi lingkungan perlu membuktikan dukungan IPv6.

## Decision

Utamakan satu soket UDP IPv6 dengan penerimaan IPv4 yang sudah diaktifkan. Jika gagal, lepaskan upaya itu dan ikat IPv4. Pisahkan identitas alamat dari cara penulisannya oleh sistem operasi.

## Rationale

Pemetaan di satu batas I/O mencegah satu peer muncul sebagai dua calon. Perbandingan alamat yang sama juga digunakan ketika filter 0020 aktif.

## Feature design

### Representasi dan sumber nilai

| Sumber | Bentuk di sesi | Penggunaan |
|---|---|---|
| `create` dan bind sistem | `Dual` atau `V4Only` serta `local_port: u16` | Port sama untuk setiap kandidat. Jika kedua bind gagal hasilnya `Io` |
| `local_ips: [IpAddress]` milik aplikasi | `V4` empat byte atau `V6` enam belas byte. Pilih alamat unicast konkret sesuai soket dan hapus duplikat | `answer` dan `renegotiate` memakai urutan masukan yang lolos. Alamat pertama menjadi `c=IN IP4` atau `IP6` |
| `a=candidate` | Alamat numerik, komponen 1, UDP, port 1 sampai 65.535 dan bentuk kandidat yang lengkap | Simpan hingga 16 tujuan unik yang lolos. Abaikan TCP, nama `.local`, alamat tidak ditentukan, multicast dan komponen lain |
| Sumber UDP atau tujuan STUN | `Endpoint { ip, port: u16 }` dalam bentuk kanonik | Bandingkan seluruh alamat dan port. Bentuk `::ffff:a.b.c.d` menjadi IPv4. IPv6 asli dibandingkan berdasarkan 16 byte setelah penguraian |

Kembalikan IPv4 ke representasi terpetakan hanya bila diperlukan untuk operasi soket IPv6. Pada `V4Only`, singkirkan IPv6 asli. Jangan memakai kembali daftar remote untuk kandidat lokal. Simpan paling banyak 16 alamat lokal yang sesuai. Tulis kandidat `host` satu set dengan nomor dasar mulai 1 dan prioritas awal `2122260223 - 256 × indeks` seperti `append_candidates_once`.

Tanpa tujuan remote yang dapat dipakai, sesi masih boleh menerima permintaan STUN masuk sah menurut 0004. Tanpa alamat lokal, jawaban gagal sebelum publikasi. Aplikasi bertanggung jawab atas ketersediaan alamat antarmuka. Jawaban tidak mengiklankan `ice-options:trickle`.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Uji `127.0.0.1` dan `::1` pada percobaan terpisah dengan kedua alamat diumumkan. | Kedua peer menyelesaikan sesi dan membuka video lewat port jawaban. Ulangi pada LAN yang menyediakan IPv6. |
| AC-2 | Tawarkan IPv4 dan bentuk terpetakan pada port 5000 serta bentuk yang sama pada 5001. | Dua tujuan tersimpan. Balasan 5001 tidak menghabiskan transaksi 5000. |
| AC-3 | Simulasikan kegagalan bind dua keluarga. Masukkan daftar campuran lalu hanya `::1`. | Daftar campuran menyisakan IPv4. Daftar kedua gagal `NoAddress`, tanpa jawaban separuh jadi. |
| AC-4 | Tambahkan 17 kandidat sah, duplikat, TCP, nama mDNS dan port nol. | Hanya 16 tujuan unik sah pertama diperiksa, tanpa permintaan pencarian nama. |

## Build plan

1. Buktikan alur dua keluarga pada satu port dan pencocokan alamat kanonik. (AC-1, AC-2)
2. Uji kemampuan soket terbatas dan penyaringan kedua daftar secara terpisah. (AC-3, AC-4)
3. Pisahkan bukti simulasi mode soket dari hasil pada jaringan nyata. (AC-1, AC-3)

## Consequences

**Perbedaan dari C** berupa penghapusan duplikat berdasarkan byte dan penghilangan klaim trickle. Acuan membandingkan teks sebagian kandidat sebelum normalisasi. Perubahan ini bisa mengubah jumlah pemeriksaan, tetapi mempertahankan satu transaksi per tujuan.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [tailrtc_create](../../tailrtc/src/tailrtc.c#L193) · [Filter alamat lokal](../../tailrtc/src/tailrtc.c#L470) · [parse_candidate_line](../../tailrtc/src/sdp.c#L234) · [tailrtc_normalize_peer_addr](../../tailrtc/src/tailrtc_transport.c#L47) · [Sesi IPv6](../../tailrtc/tests/session/negotiation.c#L36) · [Sesi IPv4 saja](../../tailrtc/tests/session/negotiation.c#L407) · [Alamat terpetakan](../../tailrtc/tests/test_stun.c#L523)

[RFC 4291](https://datatracker.ietf.org/doc/html/rfc4291) · [RFC 8445](https://datatracker.ietf.org/doc/html/rfc8445) · [RFC 8489](https://datatracker.ietf.org/doc/html/rfc8489)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0019 · Migrasi alamat peer](0019-migrasi-alamat-peer.md) · [0020 · Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) · [0024 · Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md).
