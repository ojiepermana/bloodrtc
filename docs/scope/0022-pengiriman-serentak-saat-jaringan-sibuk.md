# 0022. Pengiriman serentak saat jaringan sibuk · done

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 8. Sesi terpadu

Aplikasi dapat memasok video, audio dan pesan sambil membaca statistik atau memperbarui batas bitrate. Ketiga jalur berbagi transport, dengan kebijakan tunggu dan pemulihan yang berbeda.

**Done when:** Saat soket kembali siap, sesi dapat melanjutkan video, melayani audio tanpa menunggu anggaran video dan meneruskan pesan yang tertahan. Aplikasi tetap bisa menutup sesi meski antrean sibuk.

## Tahapan

* [x] Rancang (spec) · `/architect Pengiriman serentak saat jaringan sibuk`
* [x] Kembangkan · `/develop Pengiriman serentak saat jaringan sibuk`
    * [x] Beri giliran untuk audio dan pesan ketika laju video dibatasi dan konfigurasi berubah. (AC-1, AC-2)
    * [x] Lanjutkan ketiga jalur setelah soket pulih tanpa kehilangan urutan atau menggandakan pesan. (AC-3)
    * [x] Hentikan seluruh kiriman saat sesi ditutup atau izin berakhir meski antrean penuh. (AC-1, AC-4)
* [x] Verifikasi · `/check verify Pengiriman serentak saat jaringan sibuk`
* [x] Uji · `/test Pengiriman serentak saat jaringan sibuk`
* [x] Ulasan independen · [Hasil](0022-pengiriman-serentak-saat-jaringan-sibuk/review-report.md)

[Verifikasi](0022-pengiriman-serentak-saat-jaringan-sibuk/development-report.md) · [Pengujian](0022-pengiriman-serentak-saat-jaringan-sibuk/test-report.md) · [Spesifikasi 0022](../specs/0022-pengiriman-serentak-saat-jaringan-sibuk.md)

[Sebelumnya 0021. Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [Berikutnya 0023. Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md)
