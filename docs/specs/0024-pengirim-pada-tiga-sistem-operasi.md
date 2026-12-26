# 0024. Pengirim pada tiga sistem operasi

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0024](../scope/0024-pengirim-pada-tiga-sistem-operasi.md) · Beta

## Summary

Pengirim macOS, Linux dan Windows menawarkan perilaku publik yang sama. Setiap sistem perlu membuktikan satu siklus dari pembuatan sampai port dapat dipakai ulang, termasuk saat jaringan tidak siap.

## Context

Perbedaan jam, soket dan pembangkitan peristiwa dari sistem operasi memengaruhi kapan koneksi pulih dan berhenti. Kompilasi lintas target belum membuktikan jalur itu berjalan.

## Requirements

Sebagai pengembang desktop, saya ingin memakai kontrak sesi yang sama pada tiga sistem dan mengetahui lingkungan mana yang sudah diuji secara langsung.

* **AC-1** Setiap pengirim menjalankan skenario video, Opus, pesan dua arah, statistik, perubahan laju dan penutupan melalui operasi publik yang sama.
* **AC-2** Kedua peran DTLS, H.264, H.265 dan Main10 tetap tersedia pada pengirim. Kemampuan peer dicatat terpisah.
* **AC-3** Pemilihan IPv4 dan IPv6, migrasi, penyaringan Tailscale, jam dan penantian soket memiliki hasil yang setara di lingkungan yang mendukungnya.
* **AC-4** Sesudah penutupan normal, dari callback atau setelah gagal, sumber daya lokal dilepas dan sesi baru dapat dibuka.
* **AC-5** Setiap hasil menyebut sistem, arsitektur, alat, penyedia proteksi, jaringan dan jenis bukti. Lingkungan yang belum tersedia terlihat eksplisit.

## Options considered

* **Menduplikasi alur sesi per platform** memudahkan penyesuaian OS, tetapi risiko perbedaan urutan callback dan kebijakan tinggi.
* **Kontrak sistem terbatas dan satu perilaku sesi** menyatukan pengujian. Setiap fungsi sistem membutuhkan pembuktian tersendiri.

## Decision

Pisahkan kebutuhan lingkungan menurut tanggung jawab dalam `tailrtc_platform.h` dan `tailrtc_transport.c`. Gunakan satu kumpulan masukan, kejadian dan hasil yang diharapkan di semua target. Pemilihan pustaka sistem tetap di balik kontrak ini.

## Rationale

Kegagalan bangun atau kesalahan domain waktu baru terlihat saat sesi berjalan. Pengulangan skenario dengan pengamatan peer lebih informatif daripada perbandingan nama fungsi sistem.

## Feature design

### Kontrak penyedia lingkungan

| Kebutuhan internal | Nilai dan galat yang dinormalisasi | Pengamatan |
|---|---|---|
| Bind, terima, kirim dan tutup | Soket UDP tanpa pemblokiran, `Endpoint` 0018, panjang aktual `u64`. Pisahkan interupsi, belum siap, buffer penuh dan kegagalan permanen | Port dari sistem dan alamat yang diumumkan cocok. Tidak menandai sukses bila datagram gagal |
| Tunggu dan bangun | Kesiapan baca atau tulis, sinyal produsen atau tutup, tenggat monoton terdekat | Interupsi menghitung sisa waktu. Permintaan tutup membangunkan penantian meskipun tidak ada paket baru |
| Waktu | `media_now_ns() -> u64` monoton dengan asal yang juga dapat dipakai aplikasi untuk 0014. Turunkan mikrodetik dan milidetik dari jam konsisten. Waktu Unix mikrodetik terpisah untuk NTP | Perubahan kalender tidak memperpanjang persetujuan atau timer kirim. Untuk persetujuan, gunakan waktu berlalu yang mencakup tidur sistem. Jika tidak tersedia, sinyal bangun wajib menahan keluaran sampai umur izin dapat dipastikan. Bila tidak dapat dipastikan atau sudah 30 detik, akhiri izin sesuai 0004 |
| Identitas dan pemilikan | Sumber acak aman, penyedia 0005, pegangan sumber daya dengan satu penanggung jawab pelepasan | Kegagalan menghasilkan `Protection` atau `Io`, tanpa penurunan proteksi atau pegangan yatim |

### Bukti per pengirim

Gunakan identitas hasil `run_id` lokal yang sama dengan 0025 dan 0026. Simpan versi OS dan kernel atau build sistem, CPU dan arsitektur, versi Blood, revisi proyek, mode build, penyedia DTLS dan SRTP beserta versinya, kemampuan IPv6, jalur jaringan, jenis peer, skenario, hasil, kegagalan pertama dan lokasi bukti yang disamarkan.

| Target | Variasi yang diperiksa selain rangkaian bersama |
|---|---|
| macOS | Kesesuaian asal jam tangkap dengan monoton media, bangun dari tunggu dan pelepasan soket setelah callback |
| Linux | Peristiwa terinterupsi, izin soket dua keluarga, sistem IPv4 saja serta normalisasi alamat terpetakan |
| Windows | Inisialisasi jaringan, kondisi setara `WSAEWOULDBLOCK` dan `WSAENOBUFS`, sinyal bangun dan pelepasan pegangan |

Skenario bersama berlaku untuk setiap baris. Uji codec dengan peer terkontrol bila browser tidak menawarkan profil tertentu. Pisahkan bukti tersebut dari 0025. Hasil tanpa lingkungan yang diperlukan berstatus `Blocked` dengan alasan, belum membuktikan dukungan. Jangan simpan sandi atau tangkapan desktop pengguna.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-5 | Pada setiap target jalankan sesi IPv4 dengan pola gambar, nada, ping, pembaruan batas dan pembacaan statistik. | Peer memeriksa isi, aplikasi menerima balasan dan satu catatan lingkungan lengkap tersedia per jalur. |
| AC-2, AC-3 | Jalankan dua peran DTLS dan tiga profil video. Uji loopback IPv6, migrasi, filter serta mode IPv4 saja terpisah. | Hasil sesuai spesifikasi terkait. Bedakan ketidaktersediaan jaringan dari kegagalan implementasi dan profil penerima. |
| AC-3, AC-4 | Tahan tulis, bangunkan lewat produsen, geser kalender dan minta tutup dari callback. Ulangi setelah gagal bind atau proteksi. | Tidak ada penantian pada sesi sendiri, port bebas, jumlah pegangan sesi kembali ke dasar dan sesi berikut berhasil. |
| AC-5 | Hapus versi penyedia dari satu catatan atau ganti bukti lokal dengan kompilasi saja. | Hasil tidak memenuhi bukti platform. |
| AC-3, AC-4 | Tangguhkan sistem atau penjadwal 31 detik sejak keberhasilan STUN terakhir dengan kiriman tertunda. | Setelah bangun, tidak ada kiriman media atau pesan lama. Sesi berakhir dengan `ConsentExpired`, termasuk saat jam media berhenti selama tidur. |

## Build plan

1. Jalankan siklus lengkap satu sesi dan pembukaan ulang pada tiap sistem. (AC-1, AC-4)
2. Tambahkan matriks peran, codec dan jalur jaringan dengan gangguan terkendali. (AC-2, AC-3)
3. Cocokkan catatan sumber daya dan bukti lingkungan di ketiga target. (AC-3, AC-4, AC-5)

## Consequences

Satu kontrak memudahkan perbandingan, dengan biaya lingkungan uji nyata di tiga keluarga OS. **Batas bukti** tetap mengikuti plan 05. Tidak ada OS, arsitektur atau versi yang dinyatakan lulus lewat spesifikasi ini.

## References

[Plan 1](../plan/01-peta-modul.md) · [Abstraksi platform](../../tailrtc/src/tailrtc_platform.h#L7) · [Jam sistem](../../tailrtc/src/tailrtc.c#L49) · [Penantian soket](../../tailrtc/src/tailrtc_transport.c#L423) · [Pustaka sistem](../../tailrtc/CMakeLists.txt#L141) · [Skenario sesi](../../tailrtc/tests/test_session.c#L489) · [Skenario lintas keluarga](../../tailrtc/tests/test_session_dualstack.c#L763)

[RFC 8835](https://datatracker.ietf.org/doc/html/rfc8835) · [RFC 5764](https://datatracker.ietf.org/doc/html/rfc5764)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0014 · Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) · [0018 · IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · [0020 · Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) · [0025 · Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md).
