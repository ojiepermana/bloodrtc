# 0006. Penutupan dan kegagalan sesi · done

[Indeks scope](index.md) · Sesi dan transport · Fase 2. Kendali sesi

Aplikasi dapat membuat sesi, membaca port UDP yang dipilih sistem dan menutup sesi dari luar atau dari fungsi pemberitahuan (callback). Kegagalan setelah jawaban dibuat tetap perlu dibedakan dari koneksi siap pakai.

**Done when:** Aplikasi menerima pemberitahuan saat terhubung dan satu pemberitahuan ketika koneksi terputus. Setelah penutupan atau kegagalan awal ditangani, port dapat dipakai lagi dan tidak ada callback yang mengakses data aplikasi lama.

## Tahapan

* [x] Rancang (spec) · `/architect Penutupan dan kegagalan sesi`
* [x] Kembangkan · `/develop Penutupan dan kegagalan sesi`
    * [x] Kelola soket dari pembuatan hingga port dapat dipakai kembali, termasuk saat pembuatan gagal. (AC-1, AC-4)
    * [x] Terbitkan `Connected` paling banyak sekali dan `Disconnected` sekali saat sesi yang sudah dimulai berakhir. Izinkan penutupan dari callback. (AC-2, AC-3)
    * [x] Selesaikan penutupan berulang atau serentak tanpa menyisakan kiriman maupun callback. (AC-1, AC-3, AC-4)
* [x] Verifikasi · `/check verify Penutupan dan kegagalan sesi`
* [x] Uji · `/test Penutupan dan kegagalan sesi`

[Spesifikasi 0006](../specs/0006-penutupan-dan-kegagalan-sesi.md) · [Sesi](../../session.blood) · [Verifikasi](0006-penutupan-dan-kegagalan-sesi/development-report.md) · [Ulasan](0006-penutupan-dan-kegagalan-sesi/review-report.md) · [Hasil uji](0006-penutupan-dan-kegagalan-sesi/test-report.md)

[Sebelumnya 0005. Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [Berikutnya 0007. Pengiriman H.264](0007-pengiriman-h264.md)
