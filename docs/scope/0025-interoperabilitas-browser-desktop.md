# 0025. Interoperabilitas browser desktop · in-progress

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 9. Kompatibilitas

Penerima sasaran adalah Chrome, Firefox dan Safari desktop sesuai ketersediaannya. Kemampuan pengirim dibedakan dari dukungan codec, profil dan ekstensi pada browser tertentu.

**Done when:** Sesi nyata memperlihatkan video, audio, pertukaran input dan balasan pada kombinasi yang ditargetkan. Hasil menunjukkan browser, versi, platform dan fitur yang berhasil dinegosiasikan, termasuk pilihan cadangan bila tersedia.

## Tahapan

* [x] Rancang (spec) · `/architect Interoperabilitas browser desktop`
* [ ] Kembangkan · `/develop Interoperabilitas browser desktop`
    * [ ] Buktikan pemutaran H.264, Opus dan balasan input di browser desktop nyata. (AC-1, AC-2)
    * [ ] Periksa profil HEVC, kelanjutan sesi setelah perubahan audio dan penutupan di kedua sisi. (AC-3, AC-4)
    * [ ] Catat hasil dan batasan untuk sembilan pasangan pengirim dan browser tanpa menyimpan data pribadi. (AC-1, AC-5)
* [ ] Verifikasi · `/check verify Interoperabilitas browser desktop`
* [ ] Uji · `/test Interoperabilitas browser desktop`

## Penerimaan terbatas pada macOS

Pengujian mencakup M1, M2 dan M3 pada satu Mac. Linux dan Windows ditunda. Syarat lintas sistem pada bagian Tahapan tetap terbuka.

* [x] Pengembangan dan [verifikasi macOS](0025-interoperabilitas-browser-desktop/development-report.md) untuk AC-1 sampai AC-5.
* [x] [Ulasan independen](0025-interoperabilitas-browser-desktop/review-report.md) atas implementasi macOS dan perbaikan temuan.
* [x] [Uji akhir macOS](0025-interoperabilitas-browser-desktop/test-report.md) pada revisi yang diulas.

[Hasil dan batas penerimaan macOS](0025-interoperabilitas-browser-desktop/final-report.md)

[Spesifikasi 0025](../specs/0025-interoperabilitas-browser-desktop.md)

## Target kompatibilitas

Sistem pengirim dan sistem penerima bisa berbeda. Untuk setiap pengirim, sasaran mencakup ketiga keluarga browser pada perangkat penerima yang menyediakannya. Contohnya, pengirim Windows dapat berpasangan dengan Safari pada macOS.

| Pengirim Blood | Chrome desktop | Firefox desktop | Safari desktop |
|---|---|---|---|
| macOS | Target | Target | Target pada macOS |
| Linux | Target | Target | Target pada macOS |
| Windows | Target | Target | Target pada macOS |

H.264 menjadi jalur awal. H.265 dan Main10 tetap wajib tersedia pada pengirim di ketiga sistem. Bukti untuk profil tersebut memerlukan penerima yang menawarkannya. Keberhasilan H.264 hanya membuktikan jalur H.264. Dukungan versi sistem, arsitektur CPU atau versi browser tertentu masih memerlukan hasil nyata.

[Sebelumnya 0024. Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md) · [Berikutnya 0026. Pengukuran kinerja sesi](0026-pengukuran-kinerja-sesi.md)
