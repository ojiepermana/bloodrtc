# 0005. Identitas peer dan proteksi transport

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0005](../scope/0005-identitas-peer-dan-proteksi-transport.md) · GA

## Summary

Sertifikat yang diterima dalam DTLS harus cocok dengan identitas yang dibawa aplikasi melalui SDP. Koneksi siap setelah kedua arah proteksi media tersedia. Kontrol yang gagal diverifikasi tidak mengubah sesi.

## Context

Peer bisa bertindak sebagai klien atau server. Datagram pembuka dapat hilang atau terfragmentasi. Pada saat itu alamat sudah dapat dipilih meskipun identitas belum terbukti.

Aplikasi menjamin keaslian signaling dan izin pengguna desktop. Pustaka menjamin kecocokan sertifikat pada koneksi ini dengan sidik yang diberikan aplikasi.

## Requirements

Sebagai pemilik sesi, saya ingin menerima peristiwa siap hanya ketika media, kontrol dan pesan memiliki jalur terlindungi.

* **AC-1** Dua peran DTLS 1.2 menyelesaikan pertukaran yang sah termasuk setelah fragmen datang terbalik atau satu rangkaian pesan hilang.
* **AC-2** Sidik yang salah, profil SRTP yang tidak disepakati atau kegagalan memasang kunci tidak menghasilkan `Connected` maupun data terbuka.
* **AC-3** Video dan audio keluar menggunakan SRTP, kontrol menggunakan SRTCP dan muatan SCTP hanya melalui DTLS.
* **AC-4** Kontrol rusak, berulang, terlalu lama atau dari alamat yang belum berhak tidak memicu efek media, peristiwa ataupun perubahan statistik laporan.

## Options considered

* **Mengikat sesi pada satu backend C** memudahkan pembandingan panggilan, tetapi mengunci pilihan platform pada susunan build acuan.
* **Menetapkan kontrak penyedia DTLS dan SRTP** memungkinkan pustaka teruji di tiap sistem. Setiap kombinasi penyedia memerlukan pembuktian sendiri.

## Decision

Gunakan penyedia protokol yang telah teruji dengan validasi eksplisit identitas, profil dan perlindungan terhadap pengulangan. Kedua jalur acuan di `dtls.c` dan `dtls_openssl.c` menjadi pembanding. Spesifikasi ini tidak memilih paket dependensi atau menulis primitif kriptografi.

## Rationale

Data dari signaling dan hasil pertukaran datang pada waktu berbeda. Satu titik aktivasi sesudah semua pemeriksaan mencegah pemakaian proteksi yang baru terpasang sebagian.

## Feature design

### Identitas, peran dan hasil

| Sumber | Hasil untuk satu sesi | Jika tidak tersedia atau tidak valid |
|---|---|---|
| `create` dan sumber acak aman sistem | Pasangan kunci serta sertifikat sementara ECDSA P-256, sidik SHA-256 lokal untuk jawaban | `Protection`, lepaskan sumber daya |
| `a=setup:passive` dari peer | Lokal `active` sebagai klien, mulai setelah ICE memilih alamat | Peran yang tidak didukung gagal `InvalidOffer` |
| `active` atau `actpass` dari peer | Lokal `passive` sebagai server | Nilai hilang, ganda bertentangan atau `holdconn` ditolak |
| `a=fingerprint:sha-256` efektif | 32 oktet dari pasangan heksadesimal yang dipisahkan titik dua, cocokkan dengan sidik sertifikat peer yang diterima saat negosiasi | Format salah memberi `InvalidOffer`. Ketidakcocokan setelah jawaban memberi `Disconnected(IdentityMismatch)` |
| Hasil `use_srtp` | `SRTP_AES128_CM_SHA1_80`, bahan kunci sesuai peran melalui eksportir standar DTLS | `Disconnected(Protection)` bila profil, ekspor atau pemasangan gagal |

### Batas aktivasi

1. `Securing` hanya melayani alamat dari 0004 atau seleksi awal sah 0019. Timer diperiksa setiap 25 ms. Ikuti tenggat penyedia, dengan interval ulang awal 250 ms dan batas interval 16 detik sebagai acuan Mbed TLS. Usulan batas total pertukaran 30 detik sejak masuk `Securing`. Saat bertindak sebagai server, minta sertifikat klien secara eksplisit. Dalam kedua peran, ketiadaan sertifikat peer berakhir dengan `Disconnected(IdentityMismatch)`. Fragmen duplikat tidak memulai ulang tenggat. Kegagalan terminal memberi `HandshakeTimeout` atau `Protection`.
2. Rakit fragmen sesuai identitas pesan dan panjang deklarasi dalam batas penyedia. Abaikan datagram asing. Verifikasi sertifikat dan profil sebelum memasang konteks kirim dan terima terpisah. Hapus salinan bahan kunci sementara pada semua jalur. Hentikan timer pertukaran segera setelah DTLS terverifikasi dan kedua konteks terpasang. Simpan hasil sebagai kesiapan internal. Periksa dua syarat pada setiap perubahan ICE atau DTLS, yaitu izin aktif 0004 dan kesiapan proteksi untuk jalur yang sama. Ketika keduanya terpenuhi, aktifkan sesi tepat sekali. Sebelum itu tahan data aplikasi dan jangan mulai SCTP. Bila hanya izin yang habis, laporkan `ConsentExpired`. Saat aktif terbitkan status sekaligus, mulai SCTP bila ada, lalu beri tahu aplikasi menurut 0006.
3. Setiap arah memiliki keadaan per SSRC. Nilai awal acuan adalah 16 sumber dan jendela 64 indeks per konteks. Periksa keaslian dan pengulangan sebelum menyerahkan SRTCP ke 0009. Hanya paket sah memajukan jendela. Jika tabel penuh, tolak sumber baru tanpa menggusur riwayat aktif.
4. Callback hanya menerima peristiwa dan muatan yang sudah dibuka. Kunci, sandi, sertifikat privat, isi pesan dan SDP mentah tidak masuk statistik atau log. Lepaskan konteks terkait pada gagal dan tutup. Tidak tersedia jalur pengiriman media tanpa proteksi.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-3 | Tawarkan tiap peran. Pecah ClientHello, balik urutan fragmen dan hilangkan satu respons. | Pertukaran pulih, satu `Connected`, peer membuka SRTP dan SRTCP serta menerima data kanal melalui DTLS. |
| AC-2 | Ubah satu oktet sidik yang valid, hilangkan profil atau gagalkan pemasangan arah kedua. | Masing masing berakhir dengan alasan yang sesuai, tanpa kunci aktif parsial dan tanpa media. |
| AC-3, AC-4 | Periksa vektor acuan dan paket kontrol sah, salinan, paket termodifikasi, indeks di luar jendela dan sumber asing. | Hanya kontrol sah pertama dihitung. Kontrol sah berikutnya masih dapat diterima. |
| AC-1, AC-2 | Majukan jam melewati tenggat tanpa respons, lalu kirim fragmen lama. | Satu putus karena `HandshakeTimeout`. Sesi lama tidak hidup kembali. |
| AC-2 | Pilih peran lokal `passive` dan biarkan klien tidak menyerahkan sertifikat. Ulangi dengan sertifikat server absen pada peran lokal `active`. | `IdentityMismatch` tanpa media, SCTP atau callback koneksi. |
| AC-1, AC-2 | Selesaikan DTLS sebelum izin balik, lalu balik urutannya. Pada percobaan ketiga biarkan izin habis sesudah DTLS sukses. | Dua percobaan pertama mengaktifkan sesi sekali setelah kedua syarat. Ketiga hanya melaporkan `ConsentExpired`. |

## Build plan

1. Hubungkan dua peran dengan satu video terlindungi, satu SR dan satu pesan. (AC-1, AC-3)
2. Periksa pemulihan fragmen, kegagalan identitas, kegagalan konteks dan tenggat. (AC-1, AC-2)
3. Bandingkan vektor dan efek pengulangan per arah, SSRC dan perpindahan nomor. (AC-3, AC-4)

## Consequences

Kegagalan identitas menjadi terminal dan memerlukan sesi baru. **Perbedaan dari C** mencakup pemeriksaan format sidik lengkap sebelum jaringan dan batas total yang seragam. Contoh sidik pendek di tes parser tidak sah untuk sesi. Pada tingkat GA, tinjauan independen dan dokumentasi integrasi perlu memeriksa batas kepercayaan signaling, pembersihan rahasia dan bukti tiap penyedia.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [Pemeriksaan Mbed TLS](../../tailrtc/src/dtls.c#L488) · [Pemeriksaan OpenSSL](../../tailrtc/src/dtls_openssl.c#L412) · [Konteks per sumber](../../tailrtc/src/srtp_wrap.c#L34) · [on_dtls_completed](../../tailrtc/src/tailrtc_transport.c#L315) · [Kedua peran](../../tailrtc/tests/test_dtls_srtp.c#L76) · [Vektor SRTP](../../tailrtc/tests/test_dtls_srtp.c#L463)

[RFC 6347](https://datatracker.ietf.org/doc/html/rfc6347) · [RFC 8842](https://datatracker.ietf.org/doc/html/rfc8842) · [RFC 8122](https://datatracker.ietf.org/doc/html/rfc8122) · [RFC 5764](https://datatracker.ietf.org/doc/html/rfc5764) · [RFC 3711](https://datatracker.ietf.org/doc/html/rfc3711) · [RFC 8827](https://datatracker.ietf.org/doc/html/rfc8827)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0019 · Migrasi alamat peer](0019-migrasi-alamat-peer.md).
