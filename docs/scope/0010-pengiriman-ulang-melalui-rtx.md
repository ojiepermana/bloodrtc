# 0010. Pengiriman ulang melalui RTX · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 4. Pemulihan video

Laporan kehilangan (NACK) dapat memicu kiriman pengganti (RTX) bila pasangan PT sesuai dengan video terpilih melalui `apt`. Pemulihan bergantung pada riwayat paket yang terbatas, umur data dan anggaran kirim.

**Done when:** Peer dapat mengaitkan RTX dengan nomor paket asli. Ketika riwayat sudah hilang atau terlalu tua, aplikasi dapat diminta membuat keyframe. Tanpa RTX, permintaan keyframe melalui PLI atau FIR tetap tersedia bila disepakati.

## Tahapan

* [x] Rancang (spec) · `/architect Pengiriman ulang melalui RTX`
* [x] Kembangkan · `/develop Pengiriman ulang melalui RTX`
    * [x] Hubungkan hasil negosiasi RTX dengan NACK yang sah dan nomor paket asli di penerima. (AC-1, AC-2)
    * [x] Cari paket dalam riwayat saat nomor berputar dan minta keyframe bila riwayat tidak lagi tersedia. (AC-2, AC-3)
    * [x] Batasi pengiriman ulang dan catat pemakaian anggaran hanya setelah kiriman berhasil. (AC-3, AC-4)
* [x] Verifikasi · `/check verify Pengiriman ulang melalui RTX`
* [x] Uji · `/test Pengiriman ulang melalui RTX`

[Spesifikasi 0010](../specs/0010-pengiriman-ulang-melalui-rtx.md) · [Kode](../../rtx.blood) · [Verifikasi](0010-pengiriman-ulang-melalui-rtx/development-report.md) · [Ulasan](0010-pengiriman-ulang-melalui-rtx/review-report.md) · [Hasil uji](0010-pengiriman-ulang-melalui-rtx/test-report.md)

[Sebelumnya 0009. Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [Berikutnya 0011. Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md)
