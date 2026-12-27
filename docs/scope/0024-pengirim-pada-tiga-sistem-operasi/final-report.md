# Hasil pengirim macOS untuk scope 0024

Penerimaan ini terbatas pada macOS sesuai keputusan pengguna. [Scope tiga sistem](../0024-pengirim-pada-tiga-sistem-operasi.md) tetap berjalan. Persetujuan untuk mengirim seluruh perubahan setelah gate macOS lulus mencakup kode Windows yang belum dijalankan. Pengujian Linux dan Windows lanjutan ditunda.

## Revisi dan bukti

Sol mengulas perubahan Astra dari `76d91a8bb530ae8392cc1d912851cb1f758e9747` sampai `b54042f773c7fa47b68f4a6708294afa70318420`. Penguji terpisah menjalankan uji akhir macOS pada revisi yang diulas. Perubahan sesudahnya hanya memuat catatan penerimaan, laporan dan graf.

* [Pengembangan dan verifikasi](development-report.md#verifikasi-macos-pada-09f7917) memeriksa AC-1 sampai AC-5 untuk satu pengirim macOS. Bukti mencakup sesi berulang, pengaturan laju saat aktif, gambar, nada, pesan, statistik dan pelepasan sumber daya.
* [Ulasan independen](review-report.md) mencakup seluruh diff implementasi. Dua temuan ringan tetap terbuka. Pada pengujian Windows berikutnya, periksa pemilihan antarmuka Ethernet dan Wi-Fi. Perluas fixture jam untuk pembacaan gagal, waktu mundur dan perpindahan saat jam media berhenti.
* [Uji akhir](test-report.md) merinci hasil, lingkungan dan batas tiap skenario. Pengujian jaringan satu host tidak membuktikan komunikasi antarhost. Pengujian penangguhan menghentikan penjadwalan sesi. Profil H.265 diperiksa dengan peer terkontrol.

## Perubahan dan pemulihan

`c9576d2` memperbaiki tenggat dan umur izin. `46e86d4` menambah pengamatan media dan siklus sesi. `d683e31` dan `a048757` menambahkan port serta alat uji Windows. `fd2f34f`, `df96d5d`, `88fed07`, `09f7917` dan `b54042f` menyimpan bukti bertahap. Publikasi direncanakan langsung ke main tanpa PR.

Jika perlu membatalkan perubahan, gunakan commit pembalik dari perubahan terbaru ke terlama dan periksa konflik dengan pekerjaan setelahnya. Ulangi pengujian macOS dan perbarui graf. Risiko yang tersisa mencakup integrasi MSVC, perilaku Winsock dan siklus pegangan pada Windows. [Hasil kompilasi silang](windows-cross.md) menjelaskan batas bukti tersebut.
