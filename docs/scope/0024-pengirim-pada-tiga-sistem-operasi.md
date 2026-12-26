# 0024. Pengirim pada tiga sistem operasi · in-progress

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 9. Kompatibilitas

Pustaka Blood menargetkan macOS, Linux dan Windows dengan kemampuan publik yang sama. Perbedaan sistem dalam pemilihan alamat, waktu, penantian jaringan dan pelepasan sumber daya tidak boleh mengecilkan cakupan pada salah satu platform.

**Done when:** Aplikasi pada tiap sistem dapat menjalankan sesi media dan pesan, memakai pilihan jaringan, membaca statistik, lalu membuka sesi baru setelah penutupan. Bukti tiap platform mencantumkan lingkungan yang dipakai.

## Tahapan

* [x] Rancang (spec) · `/architect Pengirim pada tiga sistem operasi`
* [ ] Kembangkan · `/develop Pengirim pada tiga sistem operasi`
    * [ ] Jalankan sesi, lepaskan sumber daya dan buka sesi baru di macOS, Linux dan Windows. (AC-1, AC-4)
    * [ ] Bandingkan kedua peran DTLS, pilihan codec dan jalur jaringan pada tiap sistem. (AC-2, AC-3)
    * [ ] Catat lingkungan, kemampuan yang teramati dan pengujian yang belum tersedia. (AC-3, AC-4, AC-5)
* [ ] Verifikasi · `/check verify Pengirim pada tiga sistem operasi`
* [ ] Uji · `/test Pengirim pada tiga sistem operasi`

[Spesifikasi 0024](../specs/0024-pengirim-pada-tiga-sistem-operasi.md)

[Sebelumnya 0023. Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md) · [Berikutnya 0025. Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md)
