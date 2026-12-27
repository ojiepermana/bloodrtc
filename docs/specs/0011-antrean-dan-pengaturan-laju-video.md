# 0011. Antrean dan pengaturan laju video

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0011](../scope/0011-antrean-dan-pengaturan-laju-video.md) · Beta

## Summary

Pengirim menerima satu frame hanya jika semua paketnya muat. Pengatur laju membagi waktu kirim dengan RTX dan dapat menghentikan sementara antrean saat jaringan sibuk.

## Context

Ukuran NAL saja tidak menentukan jumlah slot. Ekstensi, agregasi parameter dan fragmentasi mengubah kebutuhan ruang. Sesudah penerimaan frame, soket masih dapat menolak datagram.

## Requirements

Sebagai pemanggil `send_video`, saya ingin mengetahui hasil penerimaan satu frame dan melanjutkan video setelah antrean tertahan.

* **AC-1** Besaran MTU video dan ID ekstensi menghasilkan anggaran yang sama untuk perhitungan dan pemaketan.
* **AC-2** Jika diperlukan 20 slot dan hanya ada 19, penerimaan gagal tanpa mengubah nomor RTP atau menerbitkan paket. Dengan 20 slot hasilnya 20.
* **AC-3** Anggaran membatasi lonjakan. Soket sibuk sesaat dapat dicoba kembali dengan byte terlindungi yang sama dan hanya satu pencatatan sukses.
* **AC-4** Antrean yang terlalu lama dilepas secara terukur dan pemulihan keyframe mengikuti 0009. Frame melebihi kapasitas total juga menandai penurunan target.

## Options considered

* **Menerbitkan satu paket setiap kali tersedia ruang** mengurangi waktu tunggu awal, tetapi dapat meninggalkan separuh frame saat ruang habis.
* **Menghitung lalu memesan satu frame** membutuhkan lintasan awal. Hasil `send_video` dapat ditafsirkan tepat oleh aplikasi.

## Decision

Gunakan antrean 2.048 slot dengan ruang 1.500 byte per slot sebagai titik awal. Pesan seluruh kebutuhan sebelum publikasi. Pisahkan waktu antre, waktu proteksi, dan waktu sukses UDP.

## Rationale

Contoh kapasitas `test_rtp_packetizer` menyisakan satu slot terlalu sedikit. Memeriksa total sebelum memajukan nomor urut membuat pemanggilan ulang aman setelah `QueueFull`.

## Feature design

### Anggaran dan penerimaan

`Config.mtu: u16` mengikuti arti konfigurasi video C. Nilai 0 memilih 1.200. **MTU ini parameter pemaketan video**. Panjang akhir UDP sesudah tag SRTP dan OSN RTX dicatat tersendiri. Aplikasi yang mengetahui batas datagram jalur perlu memperhitungkan tambahan itu.

| Nilai | Sumber atau rumus |
|---|---|
| `H` panjang header | 12 tanpa ekstensi, 20 dengan satu, 24 dengan keduanya. Tambahan empat byte header ekstensi dan isi dibulatkan ke kelipatan empat mengikuti demo 0001 |
| `P` muatan maksimum | `min(mtu - 20, 1180) - (H - 12)`. Hitung tanpa pengurangan melingkar. Tolak MTU eksplisit sampai 40 sebagai `InvalidConfig` |
| Ukuran aktual | `H + panjang muatan + 10` byte untuk profil 0005, ditambah 2 untuk RTX. Contoh pada `H=24` dan `P=1168` menghasilkan maksimum 1.202 byte media dan 1.204 byte RTX |
| `need: u32` | Jumlah paket parameter dan NAL menurut 0007 atau 0008. Cek luapan dan ruang proteksi sebelum mengisi slot |
| `send_video` | Bila `need > 2048` beri `FrameTooLarge`. Bila `need > free` beri `QueueFull`. Keduanya menambah satu penolakan dan menandai pemulihan. Sukses mengembalikan `need` |

Reservasi dilindungi dari produsen lain. Kegagalan saat menyusun frame membatalkan seluruh reservasi sebelum publikasi. Setelah publikasi, setiap slot memiliki RTP, posisi TWCC opsional, waktu antre monoton dan status proteksi. Kegagalan jaringan tidak membatalkan hasil penerimaan.

### Pengaturan laju awal

`R = max(target × pengali, lantai)` dalam bit/detik. Kapasitas lonjakan dihitung dari `R / 8 × durasi` kemudian dibatasi menurut tabel. Mulai dengan anggaran penuh. Setiap putaran menambah `R / 8 × min(selisih detik, 0,05)` sampai kapasitas. Sukses UDP mengurangi panjang datagram aktual.

| Kondisi dari 0012 dan 0014 | Pengali | Lantai bit/detik | Durasi dan batas byte |
|---|---:|---:|---|
| Beban berlebih | 1,4 | 1.200.000 | 10 ms, 4.096 sampai 8.192 |
| LAN bersih dengan RTT dasar di bawah 15 ms | 2,5 | 2.500.000 | 40 ms, minimal 262.144 |
| Lainnya | 1,75 | 1.800.000 | 12 ms, 6.144 sampai 49.152 |

Saat anggaran negatif, tunggu pemulihan sebesar defisit dibagi `R / 8`. LAN bersih boleh menyelesaikan frame yang sedang berjalan. Di batas frame dengan anggaran negatif, bila kepala lebih tua dari 180 ms saat beban berlebih atau 250 ms pada kondisi lain, lepaskan antrean dan hitung slot yang hilang.

`EINTR` mengulang operasi. `EAGAIN` atau `EWOULDBLOCK` menunggu siap tulis. `ENOBUFS` mencoba lagi setelah 2 ms. Selama menunggu, jangan memberi nomor TWCC atau proteksi kedua. Setelah hambatan lebih dari 150 ms, lepas kepala dan slot berikut yang lebih tua dari 150 ms. Kesalahan permanen per datagram melepas slot gagal. Hentikan selalu jika izin berakhir.

Setelah penolakan kapasitas atau pembuangan oleh pacer, minta keyframe ketika sisa antrean paling banyak 1.024 slot. Gangguan soket berkepanjangan dapat langsung meminta pemulihan. Jika dibatasi 300 ms, pertahankan satu tanda pemulihan antrean untuk putaran berikutnya.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Gunakan frame 20 paket, sisakan 19 lalu 20 slot. Ulangi dengan ekstensi yang mengubah jumlah fragmen. | Nomor awal tetap saat ditolak. Saat diterima jumlah pada hasil dan paket identik dengan hitungan baru. |
| AC-3 | Atur target 4 Mbps pada jalur biasa, tanpa beban berlebih. Paksa `EAGAIN` sekali. | Laju 7 Mbps dan kapasitas 10.500 byte. Percobaan kedua identik, satu debit sukses. |
| AC-3, AC-4 | Bandingkan hambatan 150 dan 151 ms. Ulangi dengan antrean 181 ms saat beban berlebih dan anggaran negatif. | Hanya kasus melewati ambang membuang slot. Callback dibatasi, video baru dapat melanjutkan. |
| AC-4 | Kirim frame yang memerlukan 2.049 slot pada antrean kosong. | `FrameTooLarge` tanpa slot baru. Pemilik I/O menerapkan 0012. |

## Build plan

1. Sambungkan perhitungan ke penerimaan seluruh frame dan uji batas satu slot. (AC-1, AC-2)
2. Uji pemulihan anggaran serta operasi UDP berulang dengan jam terkendali. (AC-3)
3. Verifikasi pembuangan, penghitungan slot dan pemulihan encoder. (AC-4)

## Consequences

**Perbedaan dari C** berupa publikasi atomik seluruh frame dan penolakan MTU kecil yang di C kembali ke nilai bawaan. Ini memerlukan koordinasi produsen dan ruang sementara. Batas 2.048 slot membatasi memori sekaligus ukuran maksimum satu frame.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [Anggaran muatan](../../tailrtc/src/tailrtc.c#L569) · [Pemeriksaan kapasitas](../../tailrtc/src/tailrtc_send.c#L185) · [compute_pacer_params](../../tailrtc/src/tailrtc_media.c#L144) · [Antrean tertinggal](../../tailrtc/src/tailrtc_media.c#L560) · [Soket sibuk](../../tailrtc/src/tailrtc_media.c#L657) · [Reservasi 20 paket](../../tailrtc/tests/test_rtp_packetizer.c#L507)

[RFC 8285](https://datatracker.ietf.org/doc/html/rfc8285) · [RFC 8836](https://datatracker.ietf.org/doc/html/rfc8836)

Terkait dengan [0007 · Pengiriman H.264](0007-pengiriman-h264.md) · [0008 · Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0010 · Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md).
