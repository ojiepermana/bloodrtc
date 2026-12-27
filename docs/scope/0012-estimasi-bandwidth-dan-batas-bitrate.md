# 0012. Estimasi bandwidth dan batas bitrate · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 4. Pemulihan video

Laporan kedatangan paket (TWCC) menghubungkan waktu kirim video dan RTX dengan kondisi jaringan. Aplikasi dapat mengatur bitrate minimum dan maksimum sebelum dan selama sesi. Pemberitahuan target awal untuk encoder bisa mendahului pemberitahuan koneksi.

**Done when:** Target dan laju pengiriman menanggapi penundaan, kehilangan, RTT awal, perubahan batas dan frame yang terlalu besar. Laporan terlambat, ganda atau terpotong tidak dihitung sebagai kiriman baru. Video tetap berjalan tanpa TWCC.

## Tahapan

* [x] Rancang (spec) · `/architect Estimasi bandwidth dan batas bitrate`
* [x] Kembangkan · `/develop Estimasi bandwidth dan batas bitrate`
    * [x] Terapkan batas bitrate dan laporkan perubahan target meski tanpa TWCC. (AC-1, AC-2)
    * [x] Pasangkan setiap kiriman video atau RTX yang berhasil dengan umpan balik TWCC yang sah paling banyak sekali. (AC-3)
    * [x] Sesuaikan target dan laju kirim ketika jaringan memburuk atau pulih. (AC-4)
* [x] Verifikasi · `/check verify Estimasi bandwidth dan batas bitrate`
* [x] Uji · `/test Estimasi bandwidth dan batas bitrate`

[Spesifikasi 0012](../specs/0012-estimasi-bandwidth-dan-batas-bitrate.md) · [Kode](../../bwe.blood) · [Verifikasi](0012-estimasi-bandwidth-dan-batas-bitrate/development-report.md) · [Ulasan](0012-estimasi-bandwidth-dan-batas-bitrate/review-report.md) · [Hasil uji](0012-estimasi-bandwidth-dan-batas-bitrate/test-report.md)

[Sebelumnya 0011. Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [Berikutnya 0013. Pengiriman Opus](0013-pengiriman-opus.md)
