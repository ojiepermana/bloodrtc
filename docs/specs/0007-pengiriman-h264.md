# 0007. Pengiriman H.264

**Date**: 2026-12-26

**Status**: Accepted

[Indeks spesifikasi](index.md) · [Scope 0007](../scope/0007-pengiriman-h264.md) · Beta

## Summary

Aplikasi menyerahkan satu frame H.264 terenkode beserta waktunya. Pengirim memilih profil dari penawaran, menyusun paket sesuai ruang yang tersedia dan memberi tahu aplikasi berapa paket yang diterima.

## Context

Satu frame dapat berisi beberapa unit video (NAL). Cara menemukan batas antarunit bergantung pada format masukan. Penerima perlu mengetahui parameter gambar sebelum dapat menampilkan keyframe.

## Requirements

Sebagai pemilik encoder, saya ingin memakai keluaran Annex B atau AVCC dan mengirim gambar acuan tanpa menyusun paket RTP sendiri.

* **AC-1** H.264 mode 1 diprioritaskan secara bawaan. PT, profil dan waktu RTP hasil kirim sesuai pilihan serta masukan.
* **AC-2** Annex B dan AVCC yang mewakili unit sama menghasilkan urutan muatan yang sama. Masukan cacat ditolak utuh.
* **AC-3** Parameter keyframe lengkap dikirim sebelum gambar, tergabung dalam STAP-A bila muat dan terpisah bila perlu.
* **AC-4** Unit besar dapat disusun kembali dari FU-A. Hanya paket terakhir seluruh frame membawa marker.

## Options considered

* **Mendeteksi format dari awalan** menyederhanakan masukan, tetapi panjang AVCC tertentu menyerupai pembuka Annex B.
* **Format eksplisit** seperti `is_avcc` pada acuan memerlukan pilihan pemanggil dan menghilangkan ambiguitas tersebut.

## Decision

Gunakan `VideoFrame` dengan format eksplisit, satu validasi penuh sebelum reservasi 0011 dan aturan pemaketan mode 1 dari RFC 6184.

## Rationale

Validasi seluruh frame memastikan penghitung kebutuhan dan pemaket melihat daftar NAL yang sama. Ini mencegah kesalahan di unit terakhir menerbitkan gambar setengah jadi.

## Feature design

### Pilihan dan nilai publik

| Operasi atau nilai | Sumber | Kontrak |
|---|---|---|
| `set_preferred_codec(codec: VideoCodec)` | `H264` atau `H265` dari aplikasi | Hanya `Bound`, selain itu `WrongState`. Bawaan `H264` |
| `negotiated.video` | `H264/90000`, `packetization-mode=1` dan `profile-level-id` dari PT terpilih | `pt: u8`, `profile_level_id: str`, `fmtp: str`. Profil yang absen memakai `42e01f` |
| `send_video(frame: VideoFrame)` | `codec`, `format`, `data: [u8]`, `timestamp_90khz: u32`, `keyframe: bool` dan `sps`, `pps`, `vps` opsional berupa byte pinjaman | `u32` jumlah paket masuk, termasuk parameter. Tidak ada referensi ke buffer aplikasi setelah kembali |

Di antara PT mode 1, gunakan bobot profil acuan 500 untuk `6400` atau `640c`, 300 untuk `4d00` atau `4d40`, 200 untuk `42e0`, 100 untuk profil eksplisit lain dan 0 bila absen. Tambahkan nilai byte level terakhir. Skor tertinggi menang, lalu PT terendah. Abaikan kandidat dengan profil eksplisit selain enam digit heksadesimal. Bila H.264 tak cocok, periksa 0008. Pemanggil menjamin isi bitstream cocok dengan profil.

### Dari frame ke paket

* `AnnexB` memakai pemisah `00 00 01` atau `00 00 00 01`. `Avcc` membaca panjang empat byte, paling signifikan dahulu, tanpa menyertakan penanda itu dalam muatan. Tolak frame kosong, NAL kosong, panjang nol, data terpotong dan sisa yang tidak membentuk unit sebagai `InvalidFrame`. Format HEVC atau codec berbeda memberi `CodecMismatch`.
* Hanya saat `keyframe` dan SPS serta PPS lengkap, sisipkan keduanya sebagai NAL tanpa pemisah. Jika `1 + 2 + len(SPS) + 2 + len(PPS) <= P`, pakai STAP-A tipe 24 dengan panjang 16 bit untuk tiap parameter. Jika tidak, kirim keduanya sesuai urutan sebagai NAL tersendiri. Terapkan juga pemecahan FU-A pada parameter tunggal yang melebihi `P`. Abaikan set opsional tidak lengkap dan VPS pada H.264.
* `P` adalah anggaran muatan 0011. NAL sepanjang `L <= P` tetap utuh. Selebihnya gunakan FU-A tipe 28 dengan dua byte header, simpan tipe asli dan bagi sisa setelah satu byte header asal menjadi `ceil((L - 1) / (P - 2))` fragmen. Tandai awal dan akhir per NAL. Nomor urut maju modulo 65.536 per paket, waktu dan SSRC sama sepanjang frame. Lindungi sesuai 0005.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Tawarkan mode 0 PT 98 serta mode 1 PT 102 profil `42e01f` dan PT 108 profil `64001f`. | Jawaban dan RTP memilih 108. Tanpa mode 1 dan tanpa HEVC hasilnya `NoVideo`. |
| AC-2 | Masukkan dua NAL yang sama dengan kedua format, lalu potong satu byte pada NAL AVCC kedua. | Dua hasil sah sama setelah mengabaikan nomor urut. Yang rusak tidak memakai slot atau nomor. |
| AC-3, AC-4 | Gunakan `P=1180`, IDR 3.000 byte dan dua parameter kecil. Ulangi dengan gabungan 1.181 byte dengan tiap parameter masih muat. | Empat lalu lima paket. Fragmen berisi total 2.999 byte isi IDR. Rekonstruksi identik, hanya paket terakhir bertanda. |
| AC-4 | Kirim dua NAL tepat `P` lalu `P+1`, mulai nomor 65.535. | Satu unit utuh lalu dua fragmen dengan nomor 65.535, 0, 1 pada waktu yang sama. |
| AC-3, AC-4 | Gunakan SPS sepanjang `P+1` dan PPS kecil sebelum satu NAL gambar utuh. | Dua FU-A untuk SPS, satu PPS, lalu gambar. Semua muatan paling banyak `P` byte. |

## Build plan

1. Putar satu NAL dari kedua format dengan PT terpilih, lalu uji penolakan. (AC-1, AC-2)
2. Rekonstruksi keyframe dari parameter dan fragmen menggunakan penerima terpisah. (AC-3, AC-4)
3. Periksa batas panjang, nomor berputar dan kegagalan pada akhir frame. (AC-2, AC-4)

## Consequences

**Perbedaan dari C** berupa `CodecMismatch` dan penolakan seluruh frame saat ekor cacat. Pemaket acuan memilih cabang dari codec masukan dan pembacanya dapat berhenti setelah awalan sah. Pemecahan parameter tunggal yang melampaui anggaran juga memperketat batas ukuran dibandingkan hitungan dua slot tetap untuk parameter terpisah di C. Pemeriksaan tambahan membutuhkan satu lintasan, tetapi menghindari pengiriman codec yang keliru pada PT sah.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [score_h264_entry](../../tailrtc/src/sdp.c#L54) · [tailrtc_nal_next](../../tailrtc/src/rtp_rtcp.c#L377) · [Pemaket H.264](../../tailrtc/src/rtp_rtcp.c#L475) · [tailrtc_video_frame_packet_count](../../tailrtc/src/tailrtc_send.c#L109) · [STAP dan fragmen](../../tailrtc/tests/test_rtp_packetizer.c#L125)

[RFC 6184](https://datatracker.ietf.org/doc/html/rfc6184) · [RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0008 · Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0014 · Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md).
