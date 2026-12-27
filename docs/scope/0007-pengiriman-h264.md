# 0007. Pengiriman H.264 · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 3. Video

H.264 menjadi pilihan awal bila tersedia dalam `packetization-mode=1`. Aplikasi dapat memilih codec sebelum negosiasi dan memasok frame Annex B atau AVCC, waktu RTP, penanda gambar acuan (keyframe) serta parameter gambar SPS dan PPS.

**Done when:** Penerima dapat memutar frame kecil dan frame yang dipecah (FU-A), dengan parameter gabungan (STAP-A) atau terpisah. Profil, PT, penanda akhir frame dan ukuran paket mengikuti negosiasi serta batas ukuran kirim (MTU).

## Tahapan

* [x] Rancang (spec) · `/architect Pengiriman H.264`
* [x] Kembangkan · `/develop Pengiriman H.264`
    * [x] Pilih profil H.264 dan terima frame Annex B atau AVCC lengkap. (AC-1, AC-2)
    * [x] Kirim parameter keyframe dan pecah unit besar agar penerima dapat menyusun ulang gambar. (AC-3, AC-4)
    * [x] Jaga batas paket dan marker akhir frame saat nomor urut berputar. Tolak frame cacat secara utuh. (AC-2, AC-4)
* [x] Verifikasi · `/check verify Pengiriman H.264`
* [x] Uji · `/test Pengiriman H.264`

[Spesifikasi 0007](../specs/0007-pengiriman-h264.md) · [Pemaket](../../video.blood) · [Verifikasi](0007-pengiriman-h264/development-report.md) · [Ulasan](0007-pengiriman-h264/review-report.md) · [Hasil uji](0007-pengiriman-h264/test-report.md)

## Batas media

* Aplikasi menyediakan frame yang cocok dengan codec hasil negosiasi. Pada AVCC dan HVCC, setiap unit video (NAL) diawali penanda panjang empat byte. Mesin menangani paket dan laporan penerima. Aplikasi menghasilkan keyframe dan menyesuaikan encoder.
* ID ekstensi TWCC memungkinkan penomoran transport. Dukungan laporan `transport-cc` dari peer menentukan ketersediaan umpan balik. Nomor ini terpisah dari nomor RTP untuk NACK.
* Jumlah slot, ambang waktu, rumus estimator dan jumlah penyalinan di C menjadi bahan pembanding. Cakupan rilis menuntut antrean terbatas dan pemulihan yang terlihat oleh aplikasi, tanpa menjanjikan tata letak memori yang sama.

[Sebelumnya 0006. Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [Berikutnya 0008. Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md)
