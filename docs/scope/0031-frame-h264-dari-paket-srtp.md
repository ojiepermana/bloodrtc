# 0031. Frame H.264 dari paket SRTP · done

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Pemakai RTC menerima satu frame H.264 utuh beserta waktu RTP dan informasi keyframe. Host mengubah frame berdasarkan pilihan dari Viewer pada sesi yang sama.

**Done when:** Setelah autentikasi SRTP, penerima merakit NAL tunggal, STAP-A dan FU-A dari pengirim lama. Parameter SPS dan PPS, IDR dan frame lanjutan cocok dengan acuan. Aplikasi membaca setiap frame lengkap sekali dan tetap bisa bertukar pesan.

## Batas dan bukti

Kontrak menetapkan batas ukuran, umur buffer dan kapan konsumen melepas frame. Abaikan sumber atau tipe yang tidak disepakati. Fragmen hilang, ganda atau cacat tidak boleh menghasilkan gambar parsial. Uji aliran berurutan dahulu.

Bertumpu pada [0029](0029-koneksi-ipv4-terlindungi-untuk-receiver.md) dan [0030](0030-kanal-input-dibuka-oleh-viewer.md).

## Tahapan

* [x] Rancang (spec) · `/architect Frame H.264 dari paket SRTP`
* [x] Kembangkan penerimaan frame dan kedua aplikasi (AC-1 sampai AC-5)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0031-frame-h264-dari-paket-srtp.md) · [Hasil](0031-frame-h264-dari-paket-srtp/final-report.md)

[Sebelumnya 0030](0030-kanal-input-dibuka-oleh-viewer.md) · [Berikutnya 0032](0032-viewer-macos-menampilkan-video-dan-input.md)
