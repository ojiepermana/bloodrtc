# Interoperabilitas browser desktop pada macOS

Cakupan penerimaan 0025 terbatas pada M1, M2 dan M3. Ketiga browser memutar video H.264 dan nada Opus, mengirim input serta menerima balasan. Video dan pesan berlanjut saat audio dihentikan dan ditambahkan kembali pada koneksi yang sama. Kanal dan koneksi browser tertutup. Pengirim melepaskan port sebelum proses berakhir.

| Penerima | Hasil untuk HEVC |
| --- | --- |
| Google Chrome for Testing 161.0.8219.4 | Main dan Main10 ditawarkan dan diputar dalam sesi terpisah. |
| Firefox 162.0.2 | HEVC tidak ditawarkan. H.264 diputar sebagai cadangan. |
| Safari 27.3.1 | H.265 ditawarkan tanpa profil eksplisit. Sumber Main 8 bit diputar. Main10 belum terbukti. |

[Catatan pengembangan](development-report.md) memuat prosedur, fitur yang dinegosiasikan, hasil tiap percobaan dan batas waktu. [Ulasan Sol](review-report.md) menutup tiga temuan. [Uji akhir](test-report.md) mencatat eksekusi terpisah atas sumber yang diulas.

## Batas bukti

Semua sesi berjalan di satu Mac. Chrome dan Safari memakai loopback. Firefox memakai IPv4 pada antarmuka LAN di mesin yang sama. Tidak ada klaim antarhost, pemisahan stereo atau perilaku setiap ekstensi di jaringan. Pengujian memakai penerima audio baru setelah jeda. Pemulihan pada objek penerima lama belum terbukti. L1, L2, L3, W1, W2 dan W3 tetap NotRun. [Scope lengkap](../0025-interoperabilitas-browser-desktop.md) masih terbuka.

## Riwayat dan pemulihan

Astra menulis implementasi pada main di atas `65f09ab`. Subagent Developer dan Debugger Sol memeriksa bukti secara terpisah. Reviewer Sol dan Tester Sol menggunakan sesi baru untuk masing-masing peran.

* `29e504a` menambahkan probe Blood khusus pengujian, pengendali Node, halaman penerima dan bukti awal.
* `9a47387` mencocokkan profil dengan PT serta sumber dan mempertahankan identitas sesi yang gagal.
* `f31d6c0` membedakan penolakan izin pemutaran dari kegagalan dekode.
* `6adc57e` mencatat persetujuan atas perubahan implementasi sejak `65f09ab`.

Perubahan berikutnya terbatas pada bukti, status cakupan dan graf. Publikasi langsung ke main tanpa PR memerlukan ulasan atas seluruh diff. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, selesaikan konflik bila ada, ulangi pemeriksaan Blood dan perbarui graf. API pustaka dan pengirim produksi tidak berubah.
