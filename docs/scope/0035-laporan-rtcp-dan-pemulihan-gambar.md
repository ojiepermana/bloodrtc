# 0035. Laporan RTCP dan pemulihan gambar · done · Beta

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 12. Pemulihan video

Pengirim perlu mengetahui kualitas penerimaan dan kapan Viewer memerlukan gambar utuh baru. Receiver mengolah laporan pengirim dan memberi umpan balik melalui sesi terlindungi.

**Done when:** Pengirim membaca Receiver Report dengan sumber, jumlah kehilangan, variasi waktu kedatangan dan waktu laporan yang cocok dengan data acuan. Setelah rantai dekode putus, PLI yang disepakati memicu keyframe dan gambar pulih tanpa membuka koneksi baru.

## Batas dan bukti

Batasi permintaan berulang. Uji laporan sebelum Sender Report pertama, sumber tak dikenal dan paket kontrol yang gagal diverifikasi. Umpan balik tidak boleh mengubah sumber video lain.

Bertumpu pada [0034](0034-antrean-penerima-dengan-batas-waktu.md).

## Tahapan

* [x] Rancang (spec) · `/architect Laporan RTCP dan pemulihan gambar`
* [x] Kembangkan laporan dan pemulihan
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0035-laporan-rtcp-dan-pemulihan-gambar.md) · [Hasil](0035-laporan-rtcp-dan-pemulihan-gambar/final-report.md)

[Sebelumnya 0034](0034-antrean-penerima-dengan-batas-waktu.md) · [Berikutnya 0036](0036-pemulihan-paket-nack-dan-rtx.md)
