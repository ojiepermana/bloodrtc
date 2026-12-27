# 0009. Laporan RTCP dan permintaan keyframe · done

[Indeks scope](index.md) · Media dan umpan balik · Fase 4. Pemulihan video

Laporan kontrol RTCP menghubungkan waktu kirim dengan laporan penerima. Penerima dapat meminta gambar acuan baru (keyframe) melalui PLI atau FIR saat rangkaian gambar terputus.

**Done when:** Peer menerima laporan pengirim (SR), aplikasi dapat melihat RTT dari laporan penerima (RR) yang relevan, dan permintaan gambar baru sampai ke aplikasi tanpa membanjirinya saat laporan berulang.

## Tahapan

* [x] Rancang (spec) · `/architect Laporan RTCP dan permintaan keyframe`
* [x] Kembangkan · `/develop Laporan RTCP dan permintaan keyframe`
    * [x] Terbitkan laporan untuk tiap sumber aktif dan perbarui RTT dari laporan penerima yang cocok. (AC-1, AC-2)
    * [x] Batasi permintaan keyframe dari PLI dan FIR serta abaikan FIR berulang. (AC-3)
    * [x] Saring sumber laporan dan tolak datagram rusak tanpa menerapkan sebagian isinya. (AC-2, AC-4)
* [x] Verifikasi · `/check verify Laporan RTCP dan permintaan keyframe`
* [x] Uji · `/test Laporan RTCP dan permintaan keyframe`

[Spesifikasi 0009](../specs/0009-laporan-rtcp-dan-permintaan-keyframe.md) · [Kode](../../media.blood) · [Verifikasi](0009-laporan-rtcp-dan-permintaan-keyframe/development-report.md) · [Ulasan](0009-laporan-rtcp-dan-permintaan-keyframe/review-report.md) · [Hasil uji](0009-laporan-rtcp-dan-permintaan-keyframe/test-report.md)

[Sebelumnya 0008. Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) · [Berikutnya 0010. Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md)
