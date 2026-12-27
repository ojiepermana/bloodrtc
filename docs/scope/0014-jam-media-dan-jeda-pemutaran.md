# 0014. Jam media dan jeda pemutaran · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 5. Audio

Aplikasi dapat memberi acuan waktu tangkap bersama dalam nanodetik. Laporan pengirim menghubungkan jam video 90 kHz dan audio 48 kHz ke waktu bersama. Ekstensi `playout-delay` memberi petunjuk jeda pemutaran video kepada penerima.

**Done when:** Peer dapat mengaitkan waktu kedua media dan tetap menerima laporan saat acuan bersama tidak tersedia. Jika disepakati, petunjuk jeda mengikuti RTT, aktivitas audio, kehilangan dan waktu tunggu video.

## Tahapan

* [x] Rancang (spec) · `/architect Jam media dan jeda pemutaran`
* [x] Kembangkan · `/develop Jam media dan jeda pemutaran`
    * [x] Proyeksikan waktu RTP audio dan video dari satu acuan serta tangani ketiadaan acuan. (AC-1, AC-2)
    * [x] Sesuaikan jeda pemutaran dengan audio dan kondisi jaringan lalu pulihkan batas dasar. (AC-3, AC-4)
* [x] Verifikasi · `/check verify Jam media dan jeda pemutaran`
* [x] Uji · `/test Jam media dan jeda pemutaran`

[Spesifikasi 0014](../specs/0014-jam-media-dan-jeda-pemutaran.md) · [Kode](../../media.blood) · [Kebijakan jeda](../../bitrate.blood) · [Verifikasi](0014-jam-media-dan-jeda-pemutaran/development-report.md) · [Ulasan](0014-jam-media-dan-jeda-pemutaran/review-report.md) · [Hasil uji](0014-jam-media-dan-jeda-pemutaran/test-report.md)

[Sebelumnya 0013. Pengiriman Opus](0013-pengiriman-opus.md) · [Berikutnya 0015. Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md)
