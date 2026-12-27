# 0008. Pengiriman H.265 dan Main10 · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 3. Video

Aplikasi dapat mengutamakan H.265 (HEVC) dan profil Main10 sebelum menjawab. Pengirim mendukung Annex B dan HVCC, termasuk parameter VPS, SPS dan PPS. Pilihan cadangan bergantung pada codec yang ditawarkan peer.

**Done when:** Peer yang cocok menerima profil terpilih, termasuk Main10, dengan unit utuh, agregasi (AP) atau fragmen (FU). Jika pilihan utama tidak tersedia, aplikasi mengetahui codec pengganti atau kegagalan negosiasi.

## Tahapan

* [x] Rancang (spec) · `/architect Pengiriman H.265 dan Main10`
* [x] Kembangkan · `/develop Pengiriman H.265 dan Main10`
    * [x] Pilih profil HEVC Main atau Main10 sesuai tawaran dan tangani pilihan cadangan. (AC-1, AC-2)
    * [x] Kemas unit Annex B dan HVCC, termasuk agregasi parameter dan pemecahan unit besar. (AC-3, AC-4)
    * [x] Cocokkan profil dan paket dengan hasil dekode Main10 di penerima. (AC-1, AC-4)
* [x] Verifikasi · `/check verify Pengiriman H.265 dan Main10`
* [x] Uji · `/test Pengiriman H.265 dan Main10`

[Spesifikasi 0008](../specs/0008-pengiriman-h265-dan-main10.md) · [Pemaket](../../video.blood) · [Verifikasi](0008-pengiriman-h265-dan-main10/development-report.md) · [Ulasan](0008-pengiriman-h265-dan-main10/review-report.md) · [Hasil uji](0008-pengiriman-h265-dan-main10/test-report.md)

[Sebelumnya 0007. Pengiriman H.264](0007-pengiriman-h264.md) · [Berikutnya 0009. Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md)
