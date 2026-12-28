# 0032. Viewer macOS menampilkan video dan input · planned

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 11. Desktop macOS

Pengguna memilih item di Viewer dan melihat pilihan itu kembali pada gambar dari Host. Viewer memakai VideoToolbox dan Blood UI untuk menampilkan video langsung dari API penerima.

**Done when:** Dalam satu koneksi, pilihan bernomor terlihat pada gambar hasil dekode dan cocok dengan balasan kanal. Uji resolusi kecil dahulu, lalu pergantian parameter video, penutupan jendela dan pembukaan sesi baru tanpa memakai buffer lama.

## Batas dan bukti

Viewer memiliki decoder, konversi warna dan tekstur Metal sampai GPU selesai. RTC hanya menyerahkan media terenkode. Kegagalan decoder atau layar yang lambat tidak boleh menghentikan layanan jaringan.

Bertumpu pada [0031](0031-frame-h264-dari-paket-srtp.md).

## Tahapan

* [ ] Rancang (spec) · `/architect Viewer macOS menampilkan video dan input`

[Sebelumnya 0031](0031-frame-h264-dari-paket-srtp.md) · [Berikutnya 0033](0033-sesi-desktop-macos-tanpa-python.md)
