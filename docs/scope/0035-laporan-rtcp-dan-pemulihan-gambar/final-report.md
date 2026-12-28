# Hasil 0035 pada macOS arm64

**AC-1 sampai AC-5 lulus.** Pengirim menerima Receiver Report dari jalur produksi. Sesudah satu gambar rusak, Host menerima satu PLI dan menunggu RequestKeyframe sebelum mengirim IDR pilihan 42. Viewer mencocokkan tanda terima dan piksel dalam koneksi yang sama.

Astra memimpin dari main di `be7a88a`. Sol menulis implementasi dan tes. [Verifikasi](development-report.md) mencatat nilai acuan, uji dua proses dan satu kegagalan sementara ICE 0004 yang belum diketahui penyebabnya. [Dua ulasan independen](review-report.md) menghasilkan pembatasan PLI menurut peran, tes kegagalan pengiriman dan koreksi keterangan waktu NTP. Indeks spesifikasi diperbarui saat penutupan.

[Tes akhir](test-report.md) lulus pada pohon `2c21e78ef943c6d7e2c445cc4bbd8c79b60bbae0`, termasuk 199 tes workspace, 191 tes paket dan 40 kasus Chromium IPv4. Setelah itu hanya status, laporan dan graf yang berubah.

## Batas dan pemulihan versi

Uji pemulihan memakai video acuan pada satu Mac dengan IPv4 loopback. Host sengaja mengirim satu unit H.264 tanpa gambar pada RTP 93000. IDR baru dikirim pada 96000. Uji desktop biasa tetap menggunakan IDR setiap gambar. Pengukuran ini tidak menilai kualitas jaringan fisik. NACK mandiri dan RTX untuk Receiver menunggu 0036.

Profil SDP pasangan Blood mengharuskan PLI. Perbarui Host dan Viewer bersama. Satu commit untuk tugas feedback pada main tanpa PR. Untuk kembali, balikkan commit 0035 pada kedua aplikasi dan pustaka lalu uji pasangan 0034.
