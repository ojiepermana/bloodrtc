# Hasil 0037 pada macOS arm64

**AC-1 sampai AC-5 lulus.** Statistik RTC dapat dibaca tanpa UI. Host dan Viewer memakai jam monoton pada satu Mac. [Alat Blood](../../../tests/e2e/measure/README.md) memasangkan tangkapan dengan RTP yang diperpanjang, memeriksa penghitung kedua proses dan membedakan balasan dari perubahan jendela. Pengukuran berjalan tanpa Python.

Pada [tes akhir](test-report.md), tangkapan 4 cocok dengan RTP 117000. Balasan terverifikasi setelah 0,854 ms dan perubahan pilihan teramati setelah 108,139 ms. Saat dekoder ditahan, tiga gambar diganti sebelum diambil. Semuanya tercermin dalam laporan.

## Bukti dan batas

Astra memimpin dari main di `7ac40ea`. Subagen Astra memeriksa desain dan Sol menulis kode serta tes. [Verifikasi](development-report.md) mencatat satu kegagalan sementara pada uji 403. Pengulangan dan tes akhir lulus. [Empat putaran ulasan](review-report.md) oleh subagen Astra terpisah menutup empat kelompok temuan. Penguji Sol menjalankan regresi pada revisi workflow `f3ac8ebd87707f3286c130709ecb80f2f5b61ad9af767438df0471f5b2cb8b98`. Hanya laporan, status dan graf yang berubah setelah itu.

Pengukuran memakai IPv4 loopback 120 × 80. Waktu GPU adalah batas atas sesudah pembacaan piksel. Pengamat jendela mengenali perubahan pilihan, bukan nomor frame fisik di panel. Disconnect memakai penutupan lokal. Target 1080p60 menunggu 0038.

Satu commit untuk tugas measure di main tanpa PR. Pengukuran dapat dinonaktifkan dengan menjalankan aplikasi tanpa STREAMLY_MEASURE_SESSION. Untuk memulihkan versi sebelumnya, balikkan commit 0037 dan uji ulang pasangan 0036.
