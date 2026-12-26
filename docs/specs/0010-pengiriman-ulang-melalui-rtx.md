# 0010. Pengiriman ulang melalui RTX

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0010](../scope/0010-pengiriman-ulang-melalui-rtx.md) · Beta

## Summary

Penerima melaporkan nomor video yang hilang lewat NACK. Bila pasangan RTX tersedia, pengirim dapat mengirim ulang muatan dengan identitas baru dan menyertakan nomor asli agar penerima dapat memperbaiki urutan.

## Context

Nomor urut RTP berputar dan entri lama dapat tertimpa. Mengirim ulang semua permintaan sekaligus juga dapat memperburuk kemacetan.

## Requirements

Sebagai pengembang, saya ingin kehilangan kecil diperbaiki tanpa meminta gambar baru bila muatan masih tersedia.

* **AC-1** RTX hanya aktif untuk PT `rtx/90000` dengan `apt` yang menunjuk PT video pilihan. Tanpa RTX, PLI atau FIR yang disepakati tetap bekerja.
* **AC-2** Hanya NACK yang menargetkan SSRC video asli menghasilkan paket dengan nomor asli yang benar, SSRC dan nomor RTX sendiri, waktu serta marker asal, dan nomor TWCC baru bila aktif.
* **AC-3** Paket hilang dari riwayat atau berumur lebih dari 2.000 ms dapat meminta keyframe. Duplikat terlalu cepat atau anggaran habis tidak memicu permintaan palsu.
* **AC-4** Kegagalan UDP tidak menambah total sukses, anggaran terpakai atau sampel kirim TWCC.

## Options considered

* **Meminta keyframe pada setiap kehilangan** menghemat riwayat, tetapi membebani encoder dan jaringan untuk satu paket hilang.
* **Menyimpan RTP mentah sementara** memungkinkan RTX terarah. Ruang memori dan keputusan kedaluwarsa perlu dibatasi.

## Decision

Gunakan riwayat melingkar 2.048 entri seperti `handle_nack_retransmissions`. Bedakan kegagalan menemukan paket dari pembatasan sementara. Kiriman baru mengikuti RFC 4588 dan wajib melalui SRTP.

## Rationale

SSRC RTX dan nomor barunya menjaga identitas kiriman terpisah. Nomor asli di awal muatan memungkinkan penerima memperbaiki celah video yang tepat.

## Feature design

### Kontrak internal

| Sumber | Nilai atau aturan |
|---|---|
| SDP dan pengirim | Pilih PT RTX cocok terendah, umumkan pasangan SSRC melalui `FID`. NACK umum perlu ditawarkan. Catat ukuran header, posisi TWCC opsional, muatan, nomor lengkap `u16`, generasi, waktu kirim monoton dan waktu RTX sukses terakhir |
| NACK sah 0009 | Harus cocok dengan SSRC video asli. Abaikan SSRC audio dan RTX. Setiap pasangan PID dan bitmap BLP menghasilkan PID lalu `PID + 1 + indeks bit` untuk setiap bit aktif, modulo 65.536. Ambil paling banyak 256 nomor unik sesuai urutan |
| Riwayat | Indeks `seq mod 2048`. Wajib cocok nomor, generasi pengiriman dan umur dalam `0..2000` ms. Entri baru layak dipakai setelah UDP asli berhasil |
| Muatan RTX | Salin timestamp dan marker. Gunakan PT, SSRC dan urutan RTX. Awali muatan dengan dua byte nomor asli (OSN) paling signifikan dahulu. Sisakan ruang sesuai 0011 dan lindungi kembali |

### Pengendalian beban

Jeda per paket adalah `clamp(floor(0,65 × RTT), 10, 60)` ms, dengan RTT acuan 20 ms jika belum diketahui. RTT positif di bawah 15 ms dianggap rendah. Jalur padat berarti estimator menyatakan beban berlebih atau penundaan antrean mencapai 40 ms.

| Kondisi | Paket sukses maksimum per laporan | Utang anggaran maksimum |
|---|---:|---:|
| RTT rendah, padat | 16 | 16.384 byte |
| RTT rendah, biasa | 24 | 24.576 byte |
| RTT lain, padat | 24 | 24.576 byte |
| RTT lain, biasa | 40 | 40.960 byte |

Hentikan pemeriksaan saat utang mencapai batas. Kurangi anggaran bersama hanya pada sukses dan batasi utang pada nilai tabel. Nomor yang sudah dipakai untuk proteksi tidak dipakai ulang untuk isi lain. Bila UDP gagal, lepaskan percobaan itu. NACK baru dapat mencoba kembali. Jika setidaknya satu entri yang diperiksa hilang, minta satu keyframe melalui 0009. Tidak ada API permintaan RTX manual.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Tawarkan video PT 108 dengan RTX 109 `apt=108`, lalu ubah ke `apt=96`. | Hanya sesi pertama memiliki pasangan 109. PLI tetap dapat mencapai aplikasi di sesi kedua. |
| AC-2 | Kirim PID 65.535 dengan dua bit terendah aktif, semua entri tersedia. | Peer membaca OSN 65.535, 0 dan 1 serta muatan asal. Nomor transport berbeda dari kiriman asli. |
| AC-3 | Pada RTT 20 ms, ulangi setelah 12 dan 13 ms. Uji pula umur 2.000 dan 2.001 ms serta indeks tertimpa. | Pengulangan pertama ditekan. Kedua boleh. Hanya data kedaluwarsa atau hilang memicu pemulihan gambar. |
| AC-3, AC-4 | Habiskan anggaran lalu buka lagi dan gagalkan UDP satu kali. | Tidak ada tambahan hitungan sukses atau callback karena pembatasan. NACK berikutnya bisa berhasil. |
| AC-2, AC-3 | Laporkan PID yang sama pada SSRC audio, SSRC RTX dan sumber asing, lalu gunakan SSRC video asli. | Ketiga laporan awal tidak menambah hitungan NACK, RTX atau permintaan keyframe. Hanya laporan video asli dapat memicu pengiriman. |

## Build plan

1. Buktikan satu pemulihan melalui SDP, NACK dan pembacaan OSN di peer. (AC-1, AC-2)
2. Perluas bitmap, perputaran, kedaluwarsa dan ketidaksesuaian entri. (AC-2, AC-3)
3. Uji batas anggaran dengan video aktif dan kegagalan soket. (AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa publikasi riwayat hanya sesudah sukses UDP. Acuan menyalin RTP sebelum operasi soket. Usulan mencegah perbaikan untuk paket yang belum pernah keluar dan memerlukan penandaan keberhasilan terpisah.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [tailrtc_rtp_build_rtx_packet](../../tailrtc/src/rtp_rtcp.c#L553) · [handle_nack_retransmissions](../../tailrtc/src/tailrtc_media.c#L217) · [RTX berhasil](../../tailrtc/tests/test_session.c#L189) · [Riwayat tertimpa](../../tailrtc/tests/test_session.c#L300) · [NACK](../../tailrtc/tests/test_rtp_packetizer.c#L363)

[RFC 4585](https://datatracker.ietf.org/doc/html/rfc4585) · [RFC 4588](https://datatracker.ietf.org/doc/html/rfc4588)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
