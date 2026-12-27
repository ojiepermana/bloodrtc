# 0008. Pengiriman H.265 dan Main10

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0008](../scope/0008-pengiriman-h265-dan-main10.md) · Beta

## Summary

Aplikasi dapat mendahulukan HEVC dan meminta profil Main10. Pilihan akhir terlihat sebelum frame pertama sehingga aplikasi dapat menyesuaikan encoder jika peer hanya menawarkan profil lain.

## Context

Main10 mengatur profil video. AP menggabungkan beberapa NAL dan FU memecah satu NAL besar. Keberhasilan menyusun AP atau FU saja belum membuktikan bahwa browser dapat mendekode Main10.

## Requirements

Sebagai pemilik encoder HEVC, saya ingin mengetahui profil akhir serta pilihan cadangan agar saya dapat menyiapkan keluaran yang cocok.

* **AC-1** Preferensi HEVC dan Main10 ditetapkan sebelum negosiasi. Jika ditawarkan secara cocok, profil 2 dapat dipilih dan terlihat di jawaban serta statistik.
* **AC-2** Jika pilihan utama tidak ada, gunakan kandidat lain yang cocok atau kembalikan `NoVideo` tanpa pengirim aktif.
* **AC-3** Annex B dan HVCC mendukung unit utuh, VPS, SPS dan PPS dalam AP atau secara terpisah serta FU yang bisa direkonstruksi.
* **AC-4** Profil, PT, timestamp, batas muatan dan marker tetap benar pada frame besar dan frame dengan beberapa NAL.

## Options considered

* **Mewajibkan Main10 ketika diminta** mencegah perubahan kedalaman warna tanpa pemberitahuan, tetapi menggagalkan sesi yang bisa memakai Main.
* **Preferensi dengan hasil eksplisit** mengikuti pemilihan dalam `sdp.c`. Pemanggil harus membaca hasil sebelum mengirim.

## Decision

Gunakan prioritas codec dan profil secara terpisah. Hasil `Negotiated` menjadi sumber tunggal pilihan aktif. Gunakan pemaket HEVC sesuai RFC 7798 untuk kedua profil.

## Rationale

Pemilihan ulang oleh pemaket dapat membuat isi dan PT berbeda. Membaca pilihan final juga membedakan pengujian profil 2 dari pengujian cadangan H.264.

## Feature design

### Negosiasi

| Sumber | Nilai keluaran atau aturan |
|---|---|
| `set_preferred_codec(H265)` dan `set_prefer_h265_main10(enabled: bool)` | Simpan di `Bound`. Setelah `answer` berhasil, perubahan gagal `WrongState`. Preferensi Main10 hanya berlaku bersama preferensi H.265 |
| PT `H265/90000` dan `fmtp` | Simpan PT, parameter format, `profile-id` opsional dan level. Nilai 1 berarti Main, 2 Main10. Bedakan profil absen dari 2 |
| Kedua codec cocok | Dahulukan codec yang dipilih. Tanpa preferensi, dahulukan H.264 mode 1 |
| Satu codec cocok | Gunakan yang tersedia. HEVC tanpa Main10 dapat memilih Main. Tanpa HEVC gunakan H.264 mode 1 |
| Jawaban dan `stats()` | Tampilkan codec aktual, PT, `fmtp`, `h265_profile_id: Option<u8>` dan pasangan RTX sesuai `apt` |

Gunakan nilai awal `score_h265_entry`. Skor dasar 100 ditambah `max-recv-level-id` positif bila ada, selain itu `level-id` atau 0. Saat mengutamakan Main10 tambahkan 500 untuk 2, 200 untuk 1 dan 100 bila profil tidak dicantumkan. Pada pilihan biasa tambahkan 500 untuk 1, 200 bila absen dan 0 untuk 2. Pilih skor tertinggi lalu PT terendah. Usulan membatasi profil eksplisit ke 1 dan 2. Gunakan hanya mode dengan urutan transmisi sama dengan urutan dekode. Nilai `sprop-max-don-diff` harus absen atau nol pada PT yang diterima. Abaikan PT yang mensyaratkan nomor urut dekode tambahan (DONL atau DOND), lanjutkan ke pilihan cadangan dan jangan nyatakan mode tersebut pada jawaban.

### Pemaketan

`send_video` memakai kontrak 0007 dengan `H265` dan `AnnexB` atau `Hvcc` berpanjang empat byte berurutan dari byte terbesar. Tolak header NAL kurang dari dua byte, panjang terpotong dan format salah sebelum mengambil slot. Pemanggil memasok bitstream dan parameter sesuai profil, termasuk 10 bit bila dipilih. Mesin tidak mengubah kedalaman warna.

Pada keyframe, gunakan set lengkap VPS, SPS, PPS dalam urutan itu. AP tipe 48 memakai dua byte header dan dua byte panjang per unit. Bila `2 + 6 + jumlah panjang parameter` melebihi `P`, kirim tiap unit terpisah. Terapkan aturan FU juga pada parameter tunggal yang melebihi `P` dan masukkan semua fragmennya ke perhitungan. Set yang tidak lengkap tidak disisipkan. NAL yang melebihi `P` memakai FU tipe 49 dengan header tiga byte. Bawa tipe asal, identitas lapisan dan temporal yang sesuai, lalu bagi isi setelah dua byte header asal. Jumlah fragmen `ceil((L - 2) / (P - 3))`. Hanya paket terakhir frame memiliki marker.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Tawarkan Main PT 108, Main10 PT 110 pada level sama dan H.264. Aktifkan kedua preferensi, lalu hilangkan PT 110 dan terakhir semua HEVC. | Hasil berturut turut 110 profil 2, 108 profil 1, lalu H.264. Tanpa codec cocok hasilnya `NoVideo`. |
| AC-3, AC-4 | Kirim NAL 1.170 byte dengan `P=1168` dalam kedua format, parameter kecil dan satu NAL penutup. | AP, dua FU berisi 1.165 dan 3 byte isi, lalu unit akhir bertanda. Hasil rakitan identik. |
| AC-3, AC-4 | Besarkan parameter hingga AP tidak muat tetapi tiap unit muat. Potong header HVCC pada uji lain. | Tiga parameter terpisah berurutan. Masukan terpotong menghasilkan `InvalidFrame` tanpa paket. |
| AC-1, AC-4 | Gunakan peer yang menawarkan Main10 dan sumber 10 bit yang diketahui. | Bukti memuat profil SDP, PT pada paket dan hasil dekode profil tersebut. |
| AC-2, AC-3 | Tawarkan hanya HEVC yang mensyaratkan `sprop-max-don-diff=2`, lalu tambahkan H.264 mode 1. | Percobaan pertama gagal `NoVideo`. Kedua memilih H.264, tanpa AP atau FU HEVC. |

## Build plan

1. Hubungkan pilihan codec ke sesi dan periksa setiap jalur cadangan. (AC-1, AC-2)
2. Kirim dan rakit kembali unit, AP dan FU dengan dua format. (AC-3, AC-4)
3. Catat dekode Main10 terpisah dari uji pemaket. (AC-1, AC-4)

## Consequences

Pilihan cadangan mempertahankan sesi dengan biaya penyesuaian encoder. **Perbedaan dari C** berupa penolakan profil eksplisit di luar target, format yang membutuhkan DON dan NAL satu byte. Pemecahan satu parameter besar juga menggantikan perkiraan tetap tiga slot parameter terpisah. Acuan dapat memberi skor pada profil lain atau mengeluarkan unit pendek. Batas ini menghindari pengumuman kemampuan yang belum ditargetkan.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [score_h265_entry](../../tailrtc/src/sdp.c#L80) · [Pemilihan PT](../../tailrtc/src/sdp.c#L623) · [Pemaket HEVC](../../tailrtc/src/rtp_rtcp.c#L513) · [Main10](../../tailrtc/tests/test_sdp.c#L715) · [Rekonstruksi HEVC](../../tailrtc/tests/test_rtp_packetizer.c#L286)

[RFC 7798](https://datatracker.ietf.org/doc/html/rfc7798)

Terkait dengan [0003 · Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [0007 · Pengiriman H.264](0007-pengiriman-h264.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0025 · Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md).
