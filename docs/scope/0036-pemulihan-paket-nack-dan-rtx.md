# 0036. Pemulihan paket NACK dan RTX · done · Beta

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 12. Pemulihan video

Receiver meminta ulang paket yang hilang selama frame masih berguna. Pengirim menggunakan riwayat RTX yang sudah ada.

**Done when:** Satu paket yang hilang dapat dipulihkan sebelum tenggat dan menghasilkan satu frame. Buktikan pemetaan tipe muatan, sumber dan urutan asli. Paket asli dan salinannya yang datang bersamaan tidak menggandakan gambar atau hitungan pemulihan.

## Batas dan bukti

Jika RTX tidak disepakati, riwayat habis atau perbaikan terlambat, sesi tetap bergerak menuju keyframe berikutnya. Catat kehilangan awal dan sisa secara terpisah.

Bertumpu pada [0035](0035-laporan-rtcp-dan-pemulihan-gambar.md).

## Tahapan

* [x] Rancang (spec) · `/architect Pemulihan paket NACK dan RTX`
* [x] Kembangkan NACK dan RTX
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] done

[Spesifikasi](../specs/0036-pemulihan-paket-nack-dan-rtx.md) · [Hasil](0036-pemulihan-paket-nack-dan-rtx/final-report.md)

[Sebelumnya 0035](0035-laporan-rtcp-dan-pemulihan-gambar.md) · [Berikutnya 0037](0037-statistik-dan-pengukuran-receiver-blood.md)
