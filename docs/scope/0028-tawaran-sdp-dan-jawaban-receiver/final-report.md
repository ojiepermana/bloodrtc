# Hasil 0028 pada macOS

**AC-1 sampai AC-4 lulus.** Receiver Blood menawarkan H.264 dan data pada satu port IPv4. Pengirim lama menjawab melalui adaptor lokal. Receiver mengikat kedua teks SDP lengkap pada satu transaksi, menolak pertukaran dan menerima jawaban asli sekali saja.

[Verifikasi](development-report.md) mencakup dua pasangan dan klien eksternal. [Ulasan independen](review-report.md) menyetujui perubahan dengan satu koreksi kecil. Indeks kini memuat 27 spesifikasi, 25 di antaranya Accepted. [Tes akhir](test-report.md) meluluskan 142 tes di workspace dan paket mandiri, dua skenario Host dan 38 skenario pengirim di Chromium.

Astra memimpin, menulis spesifikasi dan mengimplementasikan API. Subagen Astra memeriksa arsitektur. Subagen Sol terpisah memeriksa rancangan, memverifikasi API dan Host, mengulas diff dan menjalankan tes akhir. Pohon yang diulas dan diuji adalah `6497f2a6f7a3afc88151c90a6b67586ae7d2bb89` di atas basis `816f67d`. Perubahan penutup mencakup laporan, status, indeks dan graf. Pengiriman langsung ke main memakai satu commit sesuai permintaan, tanpa PR. Untuk membatalkan, balikkan commit 0028 sebagai satu kesatuan dan jalankan kembali regresi pengirim.

Bukti hanya mencakup macOS arm64. Transaksi tepercaya berjalan dalam satu proses dan menerima format SDP pasangan Blood. Koneksi Receiver, nominasi ICE dan proteksi menunggu [0029](../0029-koneksi-ipv4-terlindungi-untuk-receiver.md). Belum ada penerimaan video atau pesan melalui Receiver.
