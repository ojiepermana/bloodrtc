# 0034. Antrean penerima dengan batas waktu · done · Beta

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 12. Pemulihan video

Viewer tetap responsif ketika paket tiba tidak berurutan atau decoder tertinggal. Aplikasi dapat membedakan frame yang masih bisa dilengkapi dari frame yang sudah terlambat.

**Done when:** Urutan yang dapat dipulihkan menghasilkan gambar benar meski nomor paket atau waktu RTP berputar. Frame kedaluwarsa dibuang sekali dengan alasan yang terlihat. Batas byte, jumlah frame dan waktu tetap terjaga saat decoder tertahan, lalu input dan video kembali berjalan.

## Batas dan bukti

Uji paket ganda, celah di tengah fragmen, antrean penuh dan penutupan dengan frame yang masih dipinjam. Bandingkan hasil dengan sesi tanpa gangguan.

Bertumpu pada [0033](0033-sesi-desktop-macos-tanpa-python.md).

## Tahapan

* [x] Rancang (spec) · `/architect Antrean penerima dengan batas waktu`
* [x] Kembangkan antrean dan uji penerimaan
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0034-antrean-penerima-dengan-batas-waktu.md) · [Hasil](0034-antrean-penerima-dengan-batas-waktu/final-report.md)

[Sebelumnya 0033](0033-sesi-desktop-macos-tanpa-python.md) · [Berikutnya 0035](0035-laporan-rtcp-dan-pemulihan-gambar.md)
