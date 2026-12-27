# 0011. Antrean dan pengaturan laju video · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 4. Pemulihan video

Aplikasi dapat mengatur MTU dan mengetahui berapa paket dari satu frame yang masuk antrean. Pengatur laju (pacer) membatasi lonjakan kirim. Ukuran header, ekstensi dan fragmentasi ikut menentukan apakah frame muat.

**Done when:** Jika ruang yang tersedia sejak awal tidak cukup, seluruh frame ditolak. Video dapat dilanjutkan setelah soket sibuk dan pengirim dapat meminta keyframe saat antrean tertinggal.

## Tahapan

* [x] Rancang (spec) · `/architect Antrean dan pengaturan laju video`
* [x] Kembangkan · `/develop Antrean dan pengaturan laju video`
    * [x] Hitung kebutuhan slot sesuai MTU dan ekstensi sebelum menerima satu frame utuh. (AC-1, AC-2)
    * [x] Atur laju dan ulangi kiriman saat soket sibuk tanpa menghitung keberhasilan dua kali. (AC-3)
    * [x] Lepaskan antrean yang terlalu lama dan picu pemulihan gambar atau penyesuaian target. (AC-4)
* [x] Verifikasi · `/check verify Antrean dan pengaturan laju video`
* [x] Uji · `/test Antrean dan pengaturan laju video`

[Spesifikasi 0011](../specs/0011-antrean-dan-pengaturan-laju-video.md) · [Kode](../../pacer.blood) · [Verifikasi](0011-antrean-dan-pengaturan-laju-video/development-report.md) · [Ulasan](0011-antrean-dan-pengaturan-laju-video/review-report.md) · [Hasil uji](0011-antrean-dan-pengaturan-laju-video/test-report.md)

[Sebelumnya 0010. Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) · [Berikutnya 0012. Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md)
