# 0017. Pemulihan dan urutan pesan · in-progress

[Indeks scope](index.md) · DataChannel · Fase 6. Pesan

Pesan keluar dikirim secara andal dan berurutan pada kanal terpilih. Konfirmasi selektif (SACK), pengiriman ulang dan ruang yang tersedia di penerima mengatur laju pesan. Pada jalur masuk, peer dapat menandai data yang ditinggalkan melalui `FORWARD-TSN`.

**Done when:** Pertukaran pulih setelah paket hilang, datang terbalik atau penerima kehabisan ruang sementara. Jika pesan `mouse` terlambat, pesan utuh yang sudah berurutan pada `input` dapat diterima sekali tanpa menunggu pesan tersebut.

## Tahapan

* [x] Rancang (spec) · `/architect Pemulihan dan urutan pesan`
* [x] Kembangkan · `/develop Pemulihan dan urutan pesan`
    * [x] Pulihkan kiriman yang hilang dan lanjutkan pengiriman setelah ruang penerima tersedia. (AC-1, AC-2)
    * [x] Tangani perubahan SACK dan pengiriman ulang tanpa menggandakan beban kiriman. (AC-1, AC-5)
    * [x] Jaga urutan tiap aliran saat ada celah, nomor berputar atau peer meninggalkan data. (AC-3, AC-4, AC-5)
* [x] Verifikasi · `/check verify Pemulihan dan urutan pesan`
* [ ] Uji · `/test Pemulihan dan urutan pesan`

[Spesifikasi 0017](../specs/0017-pemulihan-dan-urutan-pesan.md)

[Sebelumnya 0016. Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [Berikutnya 0018. IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md)
