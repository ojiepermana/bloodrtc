# Hasil 0032 di macOS arm64

**Lulus AC-1 sampai AC-5.** [Viewer](../../../apps/desktop/viewer/README.md) memakai Blood UI, VideoToolbox dan Metal. Setelah pengguna memilih 17 atau 42, Host mengirim gambar yang memuat digit pilihan. Viewer memeriksa bentuk angka dari piksel video dan mencocokkan balasan kanal dalam satu sesi IPv4. Setiap sesi dimulai dengan 00 pada 96 × 64 dan berganti ke 120 × 80.

Astra memimpin. Sol mengimplementasikan kedua aplikasi dan tes. [Verifikasi](development-report.md) mencatat perbaikan [diagnostik tenggat](bugs/BUG-001.md) dan satu kegagalan sementara tes FIR yang tidak terulang dalam sepuluh percobaan terpisah. Setelah [ulasan pertama](review-report.md), Sol mempertahankan polling saat media gagal dan menambah tes validasi Annex B. Reviewer Astra baru menyetujui seluruh diff dengan catatan. Ringkasan indeks sudah diselaraskan.

[Tester Sol](test-report.md) menguji pohon yang diulas, `32a210d8d4dc285fa3d7bc635cc3d35781f92535`. Lulus 176 tes tanpa cache, sembilan sesi Viewer, regresi input lama, receiver, 19 tes sesi, 27 tes video, 28 tes Main10, 169 tes paket, klien eksternal serta 2 skenario Host dan 38 skenario pengirim di Chromium. Perubahan penutup terbatas pada laporan, status, indeks dan graf.

Bukti memakai gambar acuan kecil dan peristiwa penunjuk otomatis di satu Mac. Pembacaan piksel menguji render Metal tanpa mengukur waktu panel. Saat jendela ditutup, hasil pekerjaan belum diambil UI. Tes tidak menentukan apakah pekerja VideoToolbox masih berjalan. Tangkapan jendela langsung masuk 0033.

Satu commit untuk tugas viewer pada main tanpa PR. Paket RTC tetap pada perilaku basis `3306131`. Untuk kembali ke 0031, balikkan commit 0032 lalu ulangi tes input dan regresi pengirim.
