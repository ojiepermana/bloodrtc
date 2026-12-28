# Hasil 0026 pada macOS

Pengukuran satu sesi IPv4 antara Blood dan Chrome di satu Mac memenuhi AC-1 sampai AC-5. [Uji akhir](test-report.md) mencakup 18 sesi, sembilan pasangan dan satu interupsi terpisah. [Cara mengulang dan definisi metrik](development-report.md) menjelaskan media, jam dan sumber tiap angka.

Saat gangguan pada profil kehilangan, median tampilan dari tiga ulangan adalah 13,9 fps pada `65f09ab` dan 12,4 fps pada `2548fd9`. Pada profil dasar, median pada fase yang sama sekitar 23,8 fps untuk kedua revisi. Sampel singkat dan beban gambar IDR berulang membatasi interpretasi. Hasil ini tidak menetapkan target produk atau membuktikan pengaruh perubahan pustaka. Rasio kehilangan paket asli dan tersisa hanya diuji dengan data acuan.

Astra memimpin dan menulis implementasi. Subagent Sol yang berbeda menjalankan pemeriksaan Developer, diagnosis, [ulasan independen](review-report.md) dan pengujian akhir. [Jeda lintas fase](bugs/BUG-001.md) dan [identitas lingkungan](bugs/BUG-002.md) sudah diperbaiki. Kotak pengembangan, verifikasi dan uji 0026 ditutup untuk macOS. Penerimaan lintas sistem pada 0024 dan 0025 tetap terbuka. Linux dan Windows ditunda.

## Riwayat di main

* `0eef9b0` menambahkan program uji, perhitungan, tes acuan dan bukti awal.
* `977db0f` melengkapi metadata dan memperbaiki validasi fase serta hitungan duplikat.
* `73c68a2` mencatat persetujuan Sol atas kode.
* `87adedc` mencatat pengujian akhir pada sumber yang disetujui.

Pembaruan terakhir hanya mencakup dokumentasi, status dan graf. Pengiriman langsung ke main tanpa PR memerlukan ulasan seluruh perubahan sejak `2548fd9`. Untuk membatalkan, balikkan commit scope dari yang terbaru, periksa konflik, jalankan pemeriksaan Blood dan Node, lalu perbarui graf inkremental.
