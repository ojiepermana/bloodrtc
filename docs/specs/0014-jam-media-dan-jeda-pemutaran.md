# 0014. Jam media dan jeda pemutaran

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0014](../scope/0014-jam-media-dan-jeda-pemutaran.md) · Beta

## Summary

Dua jam RTP dapat berangkat dari waktu tangkap yang sama. Laporan pengirim mengaitkannya dengan waktu bersama. Jika ekstensi disepakati, pengirim juga memberi petunjuk jeda video kepada penerima.

## Context

Timestamp 90 kHz dan 48 kHz tidak dapat dibandingkan langsung. Penyesuaian jam kalender dapat terjadi sewaktu media berjalan. Demo 0001 hanya mencakup pengemasan dan sebagian aturan RTT.

## Requirements

Sebagai pemasok dua media, saya ingin penerima menghubungkan bunyi dengan gambar dari waktu tangkap yang sama, termasuk ketika acuan bersama belum diatur.

* **AC-1** Satu panggilan membentuk dua acuan RTP dengan satu asal monoton. SR audio dan video pada waktu sama menunjukkan proyeksi yang sesuai.
* **AC-2** Tanpa acuan yang dapat dipakai, setiap sumber tetap menghasilkan SR dari waktu RTP terakhir. Perubahan jam kalender tidak mengubah laju proyeksi.
* **AC-3** Ekstensi `playout-delay` hanya terbit dengan ID sah. Nilai serinya mengikuti RTT, audio, kehilangan dan penundaan antrean.
* **AC-4** Setelah audio berhenti atau gangguan mereda, batas kembali ke kebijakan dasar tanpa mempertahankan nilai tinggi selamanya.

## Options considered

* **Mengacu pada kiriman terakhir saja** tidak memerlukan jam tangkap, tetapi antrean audio dan video menambah selisih yang berbeda.
* **Mengutamakan acuan bersama** membutuhkan disiplin jam pemanggil dan tetap menyediakan jalur cadangan per sumber.

## Decision

Gunakan proyeksi `tailrtc_rtcp_build_sr_clock` dengan presisi nanodetik untuk SR dan kebijakan sesi `tailrtc_update_playout_delay` untuk petunjuk video. Pemanggil tetap menentukan waktu RTP setiap paket.

## Rationale

Mengambil selisih dari jam monoton mengisolasi proyeksi media dari koreksi kalender. Acuan bersama membuat dua frekuensi menghasilkan detik yang sama meskipun paket terakhir berbeda usia.

## Feature design

### Sumber nilai waktu

`set_media_clock(host_time_ns: u64)` menerima waktu tangkap pada jam monoton media 0024 setelah negosiasi dan sebelum pengiriman media pertama. Simpan kedua acuan sekaligus. Panggilan berikutnya sebelum kiriman pertama mengganti keduanya. Di luar tahap itu hasilnya `WrongState`. Pemanggil menurunkan timestamp paket dari asal waktu yang sama.

| Keluaran | Perhitungan dengan pembagian bulat ke bawah |
|---|---|
| `anchor_ns: Option<u64>` dan `base` | `Some(0)` sah. Untuk frekuensi `f` sebesar 90.000 atau 48.000, definisikan `ticks(ns) = detik_utuh × f + (sisa_ns × f) / 1000000000`. Ambil `base = ticks(anchor_ns)` |
| RTP dalam SR | Jika acuan ada dan `now_ns >= anchor_ns`, gunakan `base + floor(((now_ns - anchor_ns) × f + fase) / 1000000000)` dengan `fase = (sisa_ns_acuan × f) mod 1000000000`. Ambil 32 bit rendah setelah perhitungan lebar |
| Cadangan | Gunakan timestamp RTP sukses terakhir sumber ditambah proyeksi sejak waktu monoton kirimnya. Bila jam belum maju, gunakan timestamp itu saja. Tanpa kiriman sukses, belum ada SR sumber itu |
| NTP dalam SR | Detik Unix ditambah 2.208.988.800 modulo 2³², pecahan `sisa_mikrodetik × 2³² / 1000000`. Ambil kalender dan monoton pada putaran laporan yang sama |

### Petunjuk jeda pada frame baru

Gunakan ID 1 sampai 14 dari 0003, dua nilai 12 bit berurutan dalam tiga byte, minimum selalu nol dan maksimum dalam unit 10 ms. Tanpa ID, jangan sisipkan ekstensi. Simpan satu keputusan untuk seluruh frame. Evaluasi prioritas berikut pada perubahan sinyal dan sebelum memaketkan frame.

1. Audio aktif dengan sukses terakhir paling lama 2 detik memberi maksimum 35. Ketika audio itu baru berhenti atau melewati batas, kosongkan tanda audio, tetapkan 0 untuk pembaruan tersebut dan evaluasi jalur biasa pada pembaruan berikutnya.
2. Bila RTT positif tidak tersedia, pertahankan nilai sebelumnya, mulai dari 0. Gunakan RTT terbaru 0004 atau 0009. Jalur terganggu saat beban berlebih, penundaan antrean estimasi minimal 35 ms atau kehilangan minimal 2 persen. Pertahankan tanda gangguan selama 3 detik sejak sinyal terakhir, termasuk PLI, FIR atau NACK minimal empat nomor.
3. Saat terganggu, ambil `ceil(clamp(3 × RTT_ms + max(qdelay_ms, 0) + 60, 100, 350) / 10)`. Pada pembaruan pertama sesudah pulih, gunakan 0 untuk RTT di bawah 3, 2 untuk di bawah 20, selebihnya 10.
4. Pada jalur biasa, RTT di bawah 3 ms memberi 0, mulai 3 hingga kurang dari 15 memberi 2, mulai 15 hingga kurang dari 20 mempertahankan nilai, mulai 20 memberi 10. Gunakan pengemasan [demo Blood](../../rtp_rtcp.blood) sebagai pembanding.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Tetapkan acuan 1.000.000.000 ns dan ambil kedua SR pada 1.017 ms. | Waktu RTP 91.530 dan 48.816. Keduanya merepresentasikan 1,017 detik. |
| AC-2 | Tanpa acuan, kirim video waktu 90.000 lalu ambil SR 100 ms kemudian. Geser kalender 10 detik tanpa memajukan monoton. | RTP 99.000 tetap pada pembacaan kedua, bagian NTP berubah. |
| AC-3, AC-4 | Pada RTT 16 ms gunakan ID 5 dan ukur saat umur kiriman audio sukses mencapai 2.000 ms lalu 2.001 ms. Ulangi tanpa ID. | Maksimum beralih dari 35 ke 0. Tanpa ID tidak ada byte ekstensi tersebut. |
| AC-3, AC-4 | Pada RTT 10 ms beri penundaan 40 ms dan kehilangan 2 persen, lalu pulihkan selama lebih dari 3 detik. | Maksimum 13 lalu 2. Uji juga ambang demo pada 3, 15 dan 20 ms. |
| AC-1 | Uji acuan nol dan 999.999 ns dengan waktu laporan 1.000.000 ns. Atur timestamp paket terakhir ke nilai berbeda. | Kedua kasus memberi 90 tick video dan 48 tick audio. Tidak ada pemakaian jalur cadangan atau pembulatan ganda. |

## Build plan

1. Cocokkan proyeksi dua frekuensi serta jalur cadangan pada jam buatan. (AC-1, AC-2)
2. Baca header penerima saat RTT, kehilangan dan penundaan berubah. (AC-3)
3. Uji prioritas audio dan pemulihan sesudah batas waktu. (AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa acuan opsional dengan presisi nanodetik dan tahap eksplisit untuk menjaga acuan tetap stabil. C menyimpan waktu acuan monoton dalam milidetik. Perbedaan kurang dari satu milidetik diperiksa lewat vektor batas. Ketepatan hubungan audio dan video bergantung pada asal waktu aplikasi. Petunjuk jeda tidak menjamin waktu tampil di browser.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [tailrtc_set_media_clock](../../tailrtc/src/tailrtc_send.c#L17) · [Kebijakan dasar](../../tailrtc/src/rtp_rtcp.c#L43) · [Proyeksi SR](../../tailrtc/src/rtp_rtcp.c#L583) · [tailrtc_update_playout_delay](../../tailrtc/src/tailrtc_media.c#L98) · [test_media_clock_contract](../../tailrtc/tests/media_clock.c#L43)

[RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550) · [RFC 8285](https://datatracker.ietf.org/doc/html/rfc8285)

Terkait dengan [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0024 · Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md).
