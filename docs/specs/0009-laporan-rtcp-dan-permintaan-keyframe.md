# 0009. Laporan RTCP dan permintaan keyframe

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0009](../scope/0009-laporan-rtcp-dan-permintaan-keyframe.md) · Beta

## Summary

Laporan pengirim menyandingkan waktu jaringan dengan waktu media. Laporan penerima memberi sampel waktu pulang pergi. Permintaan gambar acuan dari beberapa sumber berbagi satu pembatas callback.

## Context

Penerima dapat melaporkan banyak sumber dalam satu datagram. Pengirim perlu memisahkan laporan yang sah, sampel waktu yang relevan dan pemberitahuan yang mencapai aplikasi.

## Requirements

Sebagai pemilik encoder, saya ingin mengetahui RTT dan merespons permintaan gambar baru tanpa menghasilkan keyframe untuk setiap pengulangan laporan.

* **AC-1** Setelah pengiriman RTP pertama, peer dapat membuka Sender Report (SR) untuk setiap sumber aktif dengan waktu dan penghitung yang sesuai.
* **AC-2** Receiver Report (RR) yang merujuk SR video dapat memperbarui RTT. Blok asing atau waktu yang tidak masuk akal mempertahankan sampel terakhir.
* **AC-3** PLI dan FIR untuk video yang disepakati memicu `RequestKeyframe` paling sering sekali per 300 ms. FIR dengan nomor terakhir yang sama dari sumber yang sama untuk sasaran yang sama diabaikan.
* **AC-4** Datagram rusak, tidak autentik atau berulang tidak menimbulkan efek sebagian.

## Options considered

* **Satu callback untuk setiap permintaan** memberi respons langsung tetapi dapat membuat encoder membanjiri jaringan.
* **Penghitung terpisah dan satu pembatas** mempertahankan informasi diagnostik dengan risiko menekan permintaan kedua yang sebenarnya baru.

## Decision

Ikuti pembatas `tailrtc_fire_request_keyframe`, simpan status FIR terakhir dan proses seluruh datagram setelah pemeriksaan SRTCP dan panjang semua bagiannya selesai.

## Rationale

Dua permintaan dalam satu periode pemulihan dapat dipenuhi gambar yang sama. Penghitung dan waktu callback memiliki pemakai berbeda, sehingga jumlahnya dapat berbeda.

## Feature design

### Laporan dan nilai turunan

| Jalur | Sumber dan perhitungan | Hasil |
|---|---|---|
| SR keluar | SSRC pengirim, waktu NTP dan proyeksi RTP 0014, jumlah paket dan oktet muatan RTP asli yang berhasil dikirim per sumber | SR dasar 28 byte sebelum proteksi, PT 200. Hitungan 32 bit tidak memasukkan header, proteksi atau RTX ke sumber video asli |
| RR masuk | PT 201, blok 24 byte. Untuk SSRC video dan LSR yang cocok dengan SR terkirim, ambil 32 bit tengah waktu NTP saat terima `A` dan durasi tunggu peer `DLSR` | `d = (A - LSR - DLSR) mod 2³²`. Jika `LSR != 0` dan `0 < d < 2147483648` maka `rtt_ms = 1000 × d / 65536` sebagai `f64` |
| PLI dan FIR | PT 206, format 1 memeriksa SSRC media. Format 4 memeriksa SSRC pada entri kontrol dan nomor perintah `u8` | Catat tiap jenis sah sekali per datagram. Simpan nomor FIR terakhir per pasangan SSRC pengirim laporan dan SSRC sasaran video, termasuk perputaran 255 ke 0 |
| NACK dan TWCC | PT 205 format 1 dan 15 | Teruskan ke 0010 dan 0012 bila dinegosiasikan |

Pemeriksaan SR dimulai sesudah sumber mengirim, lalu setiap 500 ms pada jam monoton. Jangan susulkan rentetan SR setelah penantian panjang. Simpan 64 LSR video sukses terbaru sebagai batas usulan. `stats()` membedakan percobaan SR dari penerimaan RR yang sah, termasuk RR tanpa sampel RTT. Sampel baru memasok 0012 dan 0014.

Periksa pengirim aktif, izin, versi 2, panjang `(words + 1) × 4`, jumlah blok dan padding. Abaikan jenis tak dikenal yang panjangnya sah. Gunakan hasil sementara sampai seluruh datagram valid. `RequestKeyframe` pertama langsung diterbitkan. Permintaan selama jeda dihitung sesuai jenisnya lalu ditekan tanpa penjadwalan ulang untuk PLI dan FIR. Kebutuhan pemulihan antrean 0011 dapat bertahan sebagai satu tanda terpisah. Pemulihan 0010 dan 0011 memakai jam pembatas yang sama. Aplikasi menghasilkan keyframe sendiri.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Kirim video dan audio, baca dua SR lalu majukan jam 499 dan 500 ms. | Waktu media berbeda sesuai frekuensi. Pada 499 ms belum ada putaran baru, pada 500 ms keduanya layak dikirim. |
| AC-2 | Pakai `A - LSR = 8192` dan `DLSR = 4096`. Ulangi dengan SSRC lain lalu LSR nol. | RTT menjadi 62,5 ms dan bertahan setelah dua RR terakhir. |
| AC-3 | PLI pada 0 ms, FIR nomor 7 pada 100 dan 301 ms, FIR nomor 8 pada 302 ms. | Dua callback pada 0 dan 302 ms. Pengulangan nomor 7 tidak menambah FIR. |
| AC-4 | Tambahkan bagian terpotong setelah PLI sah, lalu coba salinan SRTCP yang sudah diterima. | Tidak ada efek PLI, RTT atau permintaan baru dari kedua masukan. |
| AC-3 | Dua SSRC peminta berbeda mengirim FIR nomor 7 dengan sasaran sama pada 0 dan 100 ms, kemudian peminta kedua mengulang 7 pada 305 ms. | Dua FIR sah dihitung dan hanya satu callback diterbitkan. Salinan dari peminta kedua tetap dikenali. |

## Build plan

1. Hubungkan SR video dengan RR terukur, lanjutkan ke dua jam media. (AC-1, AC-2)
2. Satukan pemicu pemulihan pada satu pembatas dan periksa urutan FIR. (AC-3)
3. Validasi laporan gabungan, sumber yang keliru, serta kegagalan proteksi. (AC-2, AC-4)

## Consequences

**Perbedaan dari C** berupa pemisahan nomor FIR per peminta, pencocokan riwayat LSR, penghitung SR per kiriman sukses pada isi laporan dan validasi gabungan sebelum efek diterapkan. Acuan dapat berhenti pada bagian rusak setelah melihat bagian sah. Blood perlu penyimpanan tambahan dan akan mengabaikan laporan valid yang tercampur bagian rusak.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [tailrtc_rtcp_build_sr_clock](../../tailrtc/src/rtp_rtcp.c#L583) · [tailrtc_rtcp_parse_compound](../../tailrtc/src/rtp_rtcp.c#L625) · [tailrtc_fire_request_keyframe](../../tailrtc/src/tailrtc_transport.c#L252) · [tailrtc_handle_rtcp_packet](../../tailrtc/src/tailrtc_media.c#L338) · [Uji RTCP](../../tailrtc/tests/test_rtp_packetizer.c#L238)

[RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550) · [RFC 4585](https://datatracker.ietf.org/doc/html/rfc4585) · [RFC 5104](https://datatracker.ietf.org/doc/html/rfc5104)

Terkait dengan [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0010 · Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0014 · Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
