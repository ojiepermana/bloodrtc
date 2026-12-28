# 0032. Viewer macOS menampilkan video dan input · done

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 11. Desktop macOS

Pengguna memilih item di Viewer dan melihat pilihan itu kembali pada gambar dari Host. Viewer memakai VideoToolbox dan Blood UI untuk menampilkan video langsung dari API penerima.

**Done when:** Dalam satu koneksi, pilihan bernomor terlihat pada gambar hasil dekode dan cocok dengan balasan kanal. Uji resolusi kecil dahulu, lalu pergantian parameter video, penutupan jendela dan pembukaan sesi baru tanpa memakai buffer lama.

## Batas dan bukti

Viewer memiliki decoder, konversi warna dan tekstur Metal sampai GPU selesai. RTC hanya menyerahkan media terenkode. Kegagalan decoder atau layar yang lambat tidak boleh menghentikan layanan jaringan.

Bertumpu pada [0031](0031-frame-h264-dari-paket-srtp.md).

## Tahapan

* [x] Rancang (spec) · `/architect Viewer macOS menampilkan video dan input`
* [x] Kembangkan Viewer dan gambar acuan bernomor (AC-1 sampai AC-5)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0032-viewer-macos-menampilkan-video-dan-input.md) · [Hasil](0032-viewer-macos-menampilkan-video-dan-input/final-report.md)

[Sebelumnya 0031](0031-frame-h264-dari-paket-srtp.md) · [Berikutnya 0033](0033-sesi-desktop-macos-tanpa-python.md)
