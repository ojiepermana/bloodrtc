# 0013. Pengiriman Opus · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 5. Audio

Audio opsional memakai paket Opus hasil encoding hingga 1.200 byte dan waktu RTP 48 kHz. Negosiasi `opus/48000/2` membedakan izin kirim dari pilihan stereo. Audio punya antrean prioritas sendiri.

**Done when:** Peer yang menerima audio mendapatkan isi dan waktu Opus sesuai kesepakatan meski laju video dibatasi. Sesi video tetap berjalan saat audio tidak ditawarkan, tidak cocok atau dinonaktifkan.

## Tahapan

* [x] Rancang (spec) · `/architect Pengiriman Opus`
* [x] Kembangkan · `/develop Pengiriman Opus`
    * [x] Kirim Opus sesuai negosiasi saat video tertahan dan pertahankan video saat audio nonaktif. (AC-1, AC-3)
    * [x] Bedakan ukuran tidak sah dari antrean penuh. Lepaskan slot setelah setiap percobaan kirim. (AC-2, AC-4)
* [x] Verifikasi · `/check verify Pengiriman Opus`
* [x] Uji · `/test Pengiriman Opus`

[Spesifikasi 0013](../specs/0013-pengiriman-opus.md) · [Kode](../../media.blood) · [Verifikasi](0013-pengiriman-opus/development-report.md) · [Ulasan](0013-pengiriman-opus/review-report.md) · [Hasil uji](0013-pengiriman-opus/test-report.md)

[Sebelumnya 0012. Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [Berikutnya 0014. Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md)
