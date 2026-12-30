# Hasil 0030 pada macOS arm64

**AC-1 sampai AC-5 lulus.** Viewer meminta kanal input setelah Connected dan menunggu ACK DCEP pada SID 0. Dalam dua sesi IPv4 loopback, Host menerapkan pilihan 17 lalu 42. Viewer menerima nomor yang benar pada setiap sesi. Kedua program Blood memakai API publik RTC. Hanya SDP melewati direktori privat, tanpa perantara Python.

Astra memimpin dan menyusun spesifikasi dengan pemeriksaan arsitektur Astra dan pemeriksaan silang Sol. Sol menulis implementasi dan tes. [Verifikasi](development-report.md) mencatat perbaikan [batas polling tes](bugs/BUG-001.md). Pemicu keterlambatan awal belum diketahui. [Ulasan independen](review-report.md) oleh Astra meminta uji ACK tertahan dan koreksi hitungan spesifikasi. Peninjau Astra baru menyetujui seluruh 26 berkas sesudah perbaikan.

[Tester Sol](test-report.md) menguji tree yang sama, `fc7aeb427fe8e442e9e4ceb6c4d0dd8c861e1c1e` di atas `aea741e`. Lulus 159 tes workspace, 156 tes paket dan klien eksternal, 19 tes sesi, 11 kelompok SCTP, dua skenario Host dan 38 skenario Chromium pengirim. Perubahan penutup hanya laporan, status, indeks dan graf.

Pengiriman memakai satu commit untuk tugas input pada main tanpa PR. Untuk kembali ke 0029, balikkan commit 0030 dan jalankan kembali regresi pengirim. [Contoh Viewer](../../../apps/desktop/viewer/README.md) mengubah pilihan lokal pada satu Mac. Signaling memerlukan direktori baru yang privat dan tepercaya. Uji LAN hanya untuk pengirim lama. Perakitan H.264 menunggu 0031.
