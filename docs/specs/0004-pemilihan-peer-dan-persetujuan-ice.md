# 0004. Pemilihan peer dan persetujuan ICE

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0004](../scope/0004-pemilihan-peer-dan-persetujuan-ice.md) · Beta

## Summary

ICE memeriksa alamat yang bisa dijangkau. Sesi dapat mengenali jalur sebelum browser menominasikannya. Izin mengirim pada jalur tersebut memiliki batas waktu sendiri.

## Context

Permintaan masuk yang lolos pemeriksaan integritas membuktikan peer mengetahui kredensial sesi. Memperpanjang izin kirim memerlukan jawaban atas pemeriksaan yang dikirim ke tujuan itu. Paket media yang terus datang belum menjawab pemeriksaan tersebut.

## Requirements

Sebagai pengembang, saya ingin pengiriman berhenti bila peer mencabut persetujuan agar antrean lama tidak terus mengirim ke alamat itu.

* **AC-1** Permintaan sah pertama tanpa `USE-CANDIDATE` dapat menetapkan jalur dan `ice_connected` dengan `nominated = false`.
* **AC-2** Hanya jawaban sah untuk transaksi hidup dari IP dan port tujuan yang dapat memperbarui persetujuan serta memberi sampel RTT.
* **AC-3** Penolakan 403 sah dari tujuan aktif atau waktu tanpa persetujuan selama 30 detik menghentikan kiriman dan memicu satu pemberitahuan putus.
* **AC-4** Penolakan dari calon hanya menghapus calon. Respons yang terlambat atau digunakan ulang tidak memulihkan sesi.

## Options considered

* **Mengikuti aktivitas terakhir** hanya memerlukan satu jam, tetapi paket masuk dapat menyembunyikan hilangnya izin.
* **Mencatat transaksi per alamat** memakai ruang terbatas tambahan dan membedakan lalu lintas biasa dari balasan pemeriksaan.

## Decision

Gunakan peran `controlled` seperti di `ice_stun.c`. Pisahkan `active: Option<Endpoint>`, nominasi, transaksi keluar, dan `consent_until` menurut RFC 7675. Browser memegang peran `controlling`.

## Rationale

Balasan dari calon di jalur lain dapat tiba di antara dua pemeriksaan aktif. Kuncinya perlu memuat tujuan dan generasi jalur agar satu balasan tidak memperpanjang jalur yang salah.

## Feature design

### Kontrak STUN

| Masukan internal | Sumber nilai dan validasi | Perubahan yang diizinkan |
|---|---|---|
| `check(endpoint, now_ms)` | Kandidat 0018 atau alamat hasil STUN, waktu monoton `u64`, ID transaksi acak 96 bit, `USERNAME` berupa `remote:local` dari kedua ufrag, integritas memakai sandi peer | Kirim Binding Request dengan `ICE-CONTROLLED` tanpa nominasi. Simpan ID, tujuan kanonik, generasi, waktu kirim dan tujuan pemeriksaan bila UDP berhasil |
| Binding Request masuk | Alamat lolos 0020, header, panjang, padding dan atribut sah, `local:remote` cocok, integritas memakai sandi lokal | Balas ke pengirim dengan alamat terpetakan dan ID yang sama. Pilih jalur awal atau teruskan nominasi ke 0019 |
| Binding Success atau Error | ID belum dipakai, alamat serta generasi cocok, integritas dari sandi peer | Habiskan transaksi sekali. Untuk sukses aktif, waktu kini dikurangi waktu kirim memberi RTT. Untuk 403 ikuti aturan putus |
| `stats()` dan `Disconnected(reason)` | Hasil seleksi serta jam persetujuan | Tampilkan ICE dan sesi terpisah. Alasan terminal `ConsentRevoked` atau `ConsentExpired` |

Simpan 128 transaksi terbaru per sesi. Sisihkan tempat untuk pemeriksaan aktif yang masih menunggu agar banjir calon tidak menggusurnya. Entri tertimpa atau berumur 30 detik tidak berlaku. Keluarkan entri nonaktif tertua lebih dahulu saat penuh. Paket terpotong, nama salah, asal salah, integritas gagal atau transaksi tak dikenal tidak menghabiskan entri sah. Kredensial tetap privat.

### Waktu dan penghentian

* Sebelum ICE, periksa kandidat tiap 50 ms. Setelah ICE, periksa calon yang belum terverifikasi tiap 250 ms. Jadwalkan pemeriksaan tujuan aktif secara mandiri, jalankan juga saat calon baru terus berdatangan. Gunakan interval dasar 5 detik dengan variasi 80 sampai 120 persen menurut RFC 7675. Uji dengan jam dan variasi yang dikendalikan.
* Permintaan masuk pertama memulai pemeriksaan balik segera. Jika sukses atas pemeriksaan keluar ke kandidat tiba sebelum ada permintaan masuk, jadikan sumber yang cocok jalur awal tanpa nominasi. Sukses ini sudah memenuhi pemeriksaan balik. Usulan Blood mensyaratkan sukses pemeriksaan balik sebelum kiriman aplikasi. Selama menunggu, ICE dapat terdeteksi dan DTLS diproses. Batas awal adalah 30.000 ms dari pemilihan jalur. Selama jalur awal belum terkonfirmasi, ulangi pemeriksaan setiap 250 ms dengan transaksi baru. Sesudah sukses, setiap balasan sah aktif menetapkan `consent_until = now + 30000` ms. Permintaan berulang tidak menggeser batas itu.
* Pada `now >= consent_until` hentikan jalur sebelum memproses balasan terlambat atau mengirim, termasuk RTX langsung, laporan kontrol, data tertunda dan audio. Buang antrean dan jalankan 0006. Aplikasi dapat menutup sesi yang belum menemukan alamat kapan saja.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Terima pemeriksaan sah tanpa nominasi. Cocokkan respons pemeriksaan balik pada selisih 12 ms. | ICE aktif, nominasi tetap salah, sampel awal 12 ms dan batas baru 30.000 ms sesudah respons. |
| AC-2, AC-4 | Ulangi ID dari port lain, dengan integritas salah, lalu benar dua kali. Isi 129 transaksi. | Hanya respons benar pertama berlaku. Respons entri tertimpa diabaikan. |
| AC-3, AC-4 | Pada jalur A dengan calon B, kirim 403 sah B lalu 403 sah A. | B hilang tanpa memutus A. Setelah 403 A tidak ada keluaran aplikasi dan hanya satu `Disconnected`. |
| AC-3 | Diamkan peer hingga 29.999 dan 30.000 ms, tetap masukkan permintaan, RTCP dan data tertunda. | Sebelum batas izin masih hidup. Tepat di batas semua jalur kirim berhenti, termasuk ketika jawaban baru tiba. |
| AC-2, AC-3 | Tambahkan calon setiap 250 ms selama 35 detik sambil menjawab setiap pemeriksaan tujuan aktif dalam 10 ms. | Pemeriksaan tujuan aktif tetap berjalan dengan jeda maksimal 6 detik pada jam uji. Sesi tetap terhubung. |
| AC-1, AC-2 | Berikan sukses pemeriksaan keluar sebelum permintaan masuk pertama. | Jalur terbentuk tanpa nominasi dengan sampel RTT dan izin yang sah. |

## Build plan

1. Buktikan pemilihan awal dan satu putaran pengukuran pada dua soket. (AC-1, AC-2)
2. Tambahkan pembatasan transaksi dan kasus balasan dari calon berbeda. (AC-2, AC-4)
3. Uji kedaluwarsa dan 403 ketika antrean ketiga jalur terisi. (AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa pemeriksaan balik wajib sebelum data, variasi interval stabil dan penghentian tepat pada batas. Loop C mulai menghitung dari ICE pertama dan memeriksa selisih lebih dari 30 detik saat terhubung. Usulan ini dapat menunda kiriman pertama satu putaran jaringan dan menghindari toleransi tambahan saat kedaluwarsa.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [Pencocokan transaksi](../../tailrtc/src/ice_stun.c#L378) · [tailrtc_stun_handle_packet](../../tailrtc/src/ice_stun.c#L340) · [handle_rx_stun](../../tailrtc/src/tailrtc_transport.c#L471) · [Transaksi dan sumber](../../tailrtc/tests/test_stun.c#L308) · [Respons 403](../../tailrtc/tests/test_stun.c#L414)

[RFC 8445](https://datatracker.ietf.org/doc/html/rfc8445) · [RFC 8489](https://datatracker.ietf.org/doc/html/rfc8489) · [RFC 7675](https://datatracker.ietf.org/doc/html/rfc7675)

Terkait dengan [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0018 · IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · [0019 · Migrasi alamat peer](0019-migrasi-alamat-peer.md) · [0020 · Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md).
