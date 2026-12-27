# 0023. Statistik sesi untuk aplikasi · done

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 8. Sesi terpadu

Aplikasi dapat melihat status ICE, DTLS, sesi, SCTP dan kanal, hasil negosiasi codec, profil, parameter format, PT, ekstensi TWCC dan stereo. Statistik mencakup frame, keyframe, paket dan byte media, RTX, laporan kontrol, pembuangan, RTT, estimasi laju keluar dan target bitrate.

**Done when:** Pengembang dapat membedakan frame yang masuk antrean, percobaan kirim laporan dan paket yang berhasil dikirim. Total video mencakup RTX, sementara RTX dan audio juga memiliki penghitung tersendiri. Penerimaan perlu diamati di peer.

## Tahapan

* [x] Rancang (spec) · `/architect Statistik sesi untuk aplikasi`
* [x] Kembangkan · `/develop Statistik sesi untuk aplikasi`
    * [x] Sediakan salinan status dan hasil negosiasi per sesi tanpa rahasia atau isi aplikasi. (AC-1, AC-4)
    * [x] Kaitkan penghitung media, laporan, RTT dan laju dengan peristiwa sumber dan satuan yang tepat. (AC-2, AC-3)
    * [x] Jaga konsistensi salinan saat pengiriman, renegosiasi dan penutupan berlangsung bersamaan. (AC-1, AC-3, AC-4)
* [x] Verifikasi · `/check verify Statistik sesi untuk aplikasi`
* [x] Uji · `/test Statistik sesi untuk aplikasi`
* [x] Ulasan independen · [Hasil](0023-statistik-sesi-untuk-aplikasi/review-report.md)

[Verifikasi](0023-statistik-sesi-untuk-aplikasi/development-report.md) · [Pengujian](0023-statistik-sesi-untuk-aplikasi/test-report.md) · [Spesifikasi 0023](../specs/0023-statistik-sesi-untuk-aplikasi.md)

## Cara membaca statistik

| Pertanyaan aplikasi | Yang dapat disimpulkan |
|---|---|
| Apakah sesi siap untuk input? | Status ICE dapat bertahan setelah sesi putus. Kesiapan jalur balasan perlu dilihat dari status sesi, asosiasi SCTP dan kanal terpilih. |
| Apakah gambar hilang? | Penghitung pembuangan acuan mencakup frame yang ditolak dan slot paket yang dibuang. Satu kenaikan belum tentu berarti satu frame hilang di penerima. |
| Mengapa bitrate berubah? | Jumlah PLI, FIR, NACK, SR dan RR memberi konteks bagi RTT serta target. Batas aplikasi dan ukuran frame juga dapat mengubah target tanpa laporan baru. |
| Apakah audio sudah sampai? | Antrean audio dapat melepas paket setelah percobaan kirim yang gagal. Keberhasilan masuk antrean hanya memastikan pengirim menerima paket dari aplikasi. |

[Sebelumnya 0022. Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) · [Berikutnya 0024. Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md)
