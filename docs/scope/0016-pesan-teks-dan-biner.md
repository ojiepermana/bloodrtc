# 0016. Pesan teks dan biner · done

[Indeks scope](index.md) · DataChannel · Fase 6. Pesan

Aplikasi dapat mengirim teks UTF-8 atau biner, termasuk pesan kosong, dan menerima isi pesan sebagai byte. Batas lokal satu pesan adalah 262.144 byte (256 KiB). Batas peer yang lebih kecil membatasi pengiriman, dengan 65.536 byte bila atribut ukuran tidak ada.

**Done when:** Penerima mendapatkan pesan utuh meski pesan dipecah menjadi banyak bagian. Batas lokal tetap berlaku bila peer mengumumkan nol atau angka yang lebih besar. Aplikasi mengetahui bila pesan terlalu besar, antrean penuh atau kanal belum siap.

## Tahapan

* [x] Rancang (spec) · `/architect Pesan teks dan biner`
* [x] Kembangkan · `/develop Pesan teks dan biner`
    * [x] Kirim dan terima teks serta biner, termasuk pesan kosong dan ukuran maksimum. (AC-1, AC-2)
    * [x] Cadangkan ruang untuk semua fragmen dan rakit kembali isi sesuai urutan tiap aliran. (AC-3)
    * [x] Bedakan kegagalan ukuran, kesiapan dan kapasitas tanpa mengubah antrean. (AC-2, AC-4)
* [x] Verifikasi · `/check verify Pesan teks dan biner`
* [x] Uji · `/test Pesan teks dan biner`

[Implementasi](../../datachannel.blood) · [Verifikasi](0016-pesan-teks-dan-biner/development-report.md) · [Ulasan](0016-pesan-teks-dan-biner/review-report.md) · [Pengujian](0016-pesan-teks-dan-biner/test-report.md)

[Spesifikasi 0016](../specs/0016-pesan-teks-dan-biner.md)

[Sebelumnya 0015. Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [Berikutnya 0017. Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md)
