# 0037. Statistik dan pengukuran Receiver Blood · done · Beta

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 13. Validasi dan pemisahan

Pengembang dapat mengikuti satu pilihan dan satu frame dari Host sampai Viewer. Statistik RTC bisa dibaca tanpa memasang UI. Aplikasi pengukuran menyatukan hasil kedua sisi.

**Done when:** Data acuan memisahkan frame ditangkap, diterima, lengkap, dibuang, didekode, selesai di GPU dan teramati. Balasan pesan dibedakan dari perubahan visual. Penghitung kedua proses dapat dicocokkan dan laporan dibuat tanpa Python.

## Batas dan bukti

Gunakan waktu yang sebanding dan identitas frame yang tahan perputaran nomor. Catat data hilang serta alasan gagal. Tolak perbandingan dengan metode, beban atau seed yang hilang atau tidak cocok. Jangan menyimpan SDP mentah, gambar atau isi input pengguna.

Bertumpu pada [0033](0033-sesi-desktop-macos-tanpa-python.md) dan [0036](0036-pemulihan-paket-nack-dan-rtx.md).

## Tahapan

* [x] Rancang (spec) · `/architect Statistik dan pengukuran Receiver Blood`
* [x] Kembangkan statistik dan pengukuran
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] done

[Spesifikasi](../specs/0037-statistik-dan-pengukuran-receiver-blood.md) · [Hasil](0037-statistik-dan-pengukuran-receiver-blood/final-report.md)

[Sebelumnya 0036](0036-pemulihan-paket-nack-dan-rtx.md) · [Berikutnya 0038](0038-validasi-desktop-native-1080p60.md)
