# 0019. Migrasi alamat peer

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0019](../scope/0019-migrasi-alamat-peer.md) · Beta

## Summary

Satu sesi dapat berpindah alamat peer setelah nominasi dan pemeriksaan balik yang sah. Kunci, nomor media dan kanal tetap milik sesi yang sama. Hanya satu tujuan menerima data aplikasi pada satu waktu.

## Context

Sebelum DTLS selesai, dua calon dapat bersaing memulai pertukaran. Setelah terhubung, respons tertunda dari persaingan itu dapat tiba bersamaan dengan nominasi baru.

## Requirements

Sebagai pengguna jaringan yang berubah, saya ingin sesi berlanjut di jalur baru tanpa pengiriman ganda atau pengambilalihan oleh calon lama.

* **AC-1** Sebelum DTLS menerima paket pertama, calon yang dinominasikan dan terverifikasi dapat memulai pertukaran. Setelah pertukaran berjalan, tujuan itu dipertahankan sampai selesai atau gagal.
* **AC-2** Setelah sesi aktif, nominasi baru memerlukan balasan pemeriksaan balik yang segar sebelum pengiriman berpindah.
* **AC-3** Balasan lama, DTLS dini, alamat terlarang dan 403 dari calon tidak mengganggu sesi aktif.
* **AC-4** Migrasi IPv4 ke IPv6 maupun arah sebaliknya mempertahankan identitas, urutan, koneksi dan asosiasi yang ada.

## Options considered

* **Berpindah segera saat nominasi** memperpendek waktu transisi tetapi belum membuktikan bahwa data dapat kembali lewat jalur itu.
* **Menyimpan calon terpisah** menambah satu pemeriksaan balik dan membatasi dampak balasan lama.

## Decision

Gunakan tabel calon seperti `add_pending_peer` dan beri setiap nominasi yang masih menunggu identitas unik. Hubungkan transaksi STUN ke identitas itu serta generasi tujuan aktif.

## Rationale

Satu alamat bisa muncul kembali setelah kandidat lama dihapus. Kesamaan IP, port dan hasil integritas belum membedakan pemeriksaan lama dari persetujuan baru.

## Feature design

### Pemilik dan transisi

Pemilik I/O menyimpan satu `active` opsional, `nominated`, `dtls_rx_seen`, generasi jalur `u64` dan maksimal delapan calon. Setiap calon menyimpan `Endpoint` dari 0018, nomor nominasi lokal, status verifikasi dan waktu respons sah. Pemeriksaan alamat 0020 berlaku sebelum penambahan, penerimaan dan promosi. Kata A menunjuk alamat aktif dan B menunjuk calon tujuan baru.

| Peristiwa | Transisi dan keluaran |
|---|---|
| A belum dinominasikan dan belum menerima DTLS, B membawa `USE-CANDIDATE` sah | B menjadi calon prioritas. Pertahankan A sampai sukses pemeriksaan balik B. Bila A masih belum dinominasikan dan DTLS belum diterima saat itu, promosikan B, bersihkan sampel awal A dan gunakan RTT B. Kiriman aplikasi tetap menunggu 0004 dan 0005 |
| A sudah dinominasikan atau sudah menerima DTLS, B dinominasikan | Pertahankan A. Tambah B dan kirim pemeriksaan balik. Nominasi B berulang selama masih menunggu memakai entri yang sama |
| Sukses B sebelum DTLS selesai | Tandai B terverifikasi selama kurang dari 30.000 ms sejak respons sah pada jam persetujuan. Pada batas itu batalkan entri sebelum memproses DTLS. Sebelum paket DTLS pertama diterima, pilih B hanya bila paket DTLS sah pertama datang dari B dan verifikasi belum kedaluwarsa. Kosongkan calon lama setelah DTLS selesai. Selama proteksi siap tetapi izin awal belum lengkap, hanya pemeriksaan balik jalur terpilih dapat mengaktifkan sesi |
| Sukses B pada sesi terhubung | Cocokkan transaksi baru, IP, port, generasi aktif dan identitas calon. Pindahkan tujuan sekaligus, naikkan generasi, mulai persetujuan dari respons B, batalkan pemeriksaan calon lain |
| 403 sah atau kedaluwarsa B | Hapus B dan transaksi terkait. Penolakan atau habis izin A yang masih aktif mengikuti 0004 |
| Tabel penuh | Saat menambah calon kesembilan, lepas yang paling awal belum terverifikasi, atau paling awal jika semuanya terverifikasi. Jangan menggusur tujuan aktif |

Usia calon yang belum terverifikasi dihitung sejak penambahan pertama dengan batas 30.000 ms. Nominasi berulang tidak mengulang timer ini. Bila lokal klien dan belum menerima DTLS, pesan pembuka DTLS dapat dikirim juga ke calon terverifikasi seperti pada acuan. Jangan gandakan data aplikasi. Sesudah paket pertama diproses, calon lain tidak boleh mencampur pertukaran. Setelah migrasi, setiap pengiriman berikutnya, termasuk percobaan ulang yang tertahan, mengambil tujuan aktif terbaru. Penerimaan DTLS, SCTP dan SRTCP membaca pasangan alamat serta generasi yang sama dengan pengiriman. A lama hanya dapat ikut pemeriksaan ICE baru. Abaikan datagram kontrol dan aplikasi dari A sebelum membuka proteksi, tanpa mengubah izin, jendela pengulangan atau statistik. Data yang sudah diserahkan ke UDP tidak dapat dialihkan.

Tidak ada perintah migrasi publik. `Connected` tidak diterbitkan ulang. SSRC, PT, jam, nomor RTP, TWCC dan asosiasi SCTP bertahan. Perubahan kredensial berada di luar jalur ini.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-3 | Kirim ClientHello B sebelum balasan balik B, lalu selesaikan pertukaran pada A. Kirim balasan B yang disimpan. | B dini diabaikan. Frame berikut hanya sampai di A. Ulangi dengan B terverifikasi lebih dahulu dan paket DTLS pertama di B. |
| AC-2, AC-4 | Mulai A IPv4. Nominasikan B IPv6, tahan lalu lepaskan respons baru B. Ulangi arah sebaliknya. | Sebelum respons hanya A menerima. Sesudahnya hanya B menerima frame baru, nomor berlanjut, balasan kanal terbaca dan jumlah `Connected` tetap satu. |
| AC-2, AC-3 | Tolak B dengan 403, nominasikan kembali alamat sama dan berikan balasan lama. | A tetap aktif sampai sukses pemeriksaan baru. Izin A tidak diperpanjang oleh B. |
| AC-3 | Tambahkan sembilan calon dan jawab transaksi calon tergusur. | Kapasitas tetap delapan, tanpa perpindahan atau putus. |
| AC-1, AC-3 | A belum dinominasikan. Kirim DTLS B sebelum B menjawab pemeriksaan. Dalam percobaan lain kirim DTLS dari calon terverifikasi tepat pada usia 30.000 ms. | Kedua datagram tidak memindahkan tujuan. Kiriman sah A masih diproses bila izinnya berlaku. |
| AC-2, AC-3 | Sesudah promosi B, kirim SRTCP dan pesan terlindungi yang belum pernah diterima dari A lama. | Tidak ada efek kontrol, pesan, atau pembaruan persetujuan. Hanya B dapat memasok data aplikasi. |

## Build plan

1. Uji persaingan dua alamat sebelum dan selama pertukaran DTLS. (AC-1, AC-3)
2. Lakukan migrasi terhubung dan amati kedua soket serta kanal pesan. (AC-2, AC-4)
3. Uji penggusuran, penolakan dan penggunaan kembali alamat yang sama. (AC-3)

## Consequences

**Perbedaan dari C** berupa penundaan penggantian jalur awal sampai pemeriksaan balik sukses, penyaringan kontrol dari jalur lama, serta pengikatan eksplisit transaksi ke generasi dan nominasi. Biayanya pembatalan entri saat berpindah. Uji dengan dua soket membuktikan ke mana paket dikirim, sedangkan status terhubung saja tidak menunjukkan tujuan.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [add_pending_peer](../../tailrtc/src/tailrtc_transport.c#L138) · [Pemilihan alamat](../../tailrtc/src/tailrtc_transport.c#L500) · [handle_rx_dtls](../../tailrtc/src/tailrtc_transport.c#L566) · [ClientHello dini](../../tailrtc/tests/test_session_dualstack.c#L499) · [run_established_migration_and_delayed_resp](../../tailrtc/tests/test_session_dualstack.c#L574) · [Delapan calon](../../tailrtc/tests/test_session_dualstack.c#L659)

[RFC 8445](https://datatracker.ietf.org/doc/html/rfc8445) · [RFC 7675](https://datatracker.ietf.org/doc/html/rfc7675)

Terkait dengan [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0018 · IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · [0020 · Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md).
