# 0033. Sesi desktop macOS tanpa Python · done · GA

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 11. Desktop macOS

Host menangkap jendela aplikasi uji berkonten bergerak dan mengirimkannya ke Viewer. Pengguna mengubah pilihan di jendela sumber dari Viewer dan melihat perubahan melalui video balik.

**Done when:** Dari lingkungan bersih tanpa aiortc, interpreter Python atau proses penghubung, kedua aplikasi dapat dibangun, terhubung, bertukar video dan input, berhenti lalu tersambung lagi. Penanda gambar membuktikan perubahan nyata di Host. Penolakan izin atau hilangnya jendela menghentikan tangkapan dengan aman.

## Batas dan bukti

Batasi ScreenCaptureKit pada jendela yang dipilih dan pakai encoder VideoToolbox. Verifikasi dependensi, pohon proses dan titik masuk kedua aplikasi. Tidak ada pengiriman frame melalui berkas atau pipa alternatif di luar WebRTC.

Bertumpu pada [0032](0032-viewer-macos-menampilkan-video-dan-input.md).

## Tahapan

* [x] Rancang (spec) · `/architect Sesi desktop macOS tanpa Python`
* [x] Kembangkan sesi desktop dan uji penerimaan
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] Dokumentasikan rilis

[Spesifikasi](../specs/0033-sesi-desktop-macos-tanpa-python.md) · [Hasil](0033-sesi-desktop-macos-tanpa-python/final-report.md)

[Sebelumnya 0032](0032-viewer-macos-menampilkan-video-dan-input.md) · [Berikutnya 0034](0034-antrean-penerima-dengan-batas-waktu.md)
