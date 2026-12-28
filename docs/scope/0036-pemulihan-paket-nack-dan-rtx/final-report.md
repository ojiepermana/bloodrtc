# Hasil 0036 pada macOS arm64

**AC-1 sampai AC-5 lulus.** Receiver Blood memulihkan satu fragmen H.264 sebelum 500 ms melalui NACK dan RTX. Baik paket asli maupun RTX dapat tiba lebih dulu. Kedua urutan menghasilkan satu frame yang cocok sampai ke byte, kehilangan awal 1 dan sisa 0. Hanya RTX yang lebih dulu mengisi celah menambah hitungan perbaikan.

## Bukti

Astra memimpin dari main di `9cd3137`. Subagen Astra memeriksa desain dan Sol menulis implementasi serta tes. [Verifikasi](development-report.md) mencatat pemetaan PT 96 dan 97 melalui apt dan FID, nomor asli 0 saat putaran, pemisahan RR, jalur tanpa RTX serta pemulihan ke IDR berikutnya saat riwayat kosong.

[Tiga ulasan independen](review-report.md) oleh subagen Astra baru menghasilkan dua tes tambahan dan nomor awal RTX tetap pada tes urutan terbalik. Putaran terakhir menyetujui seluruh 22 berkas. Metadata Codex mengonfirmasi gpt-6.3-astra high untuk peninjau, gpt-6.2-sol high untuk penulis kode dan gpt-6.2-sol medium untuk penguji.

[Tes akhir](test-report.md) pada pohon `f2abb458c4dfe6a64a99a40ffa72cbacce3dcdf3` lulus dalam 14 perintah. Termasuk 207 tes workspace, 199 tes paket, 40 kasus Chromium IPv4, lima kelompok transport C dan aplikasi desktop. Penutupan hanya memperbarui laporan, status dan graf.

## Batas dan pemulihan versi

Kehilangan dikendalikan pada loopback IPv4 di satu Mac. Tes desktop memeriksa video dan input secara terpisah. Penerima hanya meminta nomor yang terdeteksi lewat celah. Kehilangan sebelum paket pertama bisa luput. Jika permintaan tunggal atau perbaikannya hilang, pemulihan tetap bergantung pada IDR. Statistik lanjutan dan pengukuran 1080p60 menunggu 0037 dan 0038.

Satu commit untuk tugas repair pada main tanpa PR sesuai urutan publikasi yang diminta. Untuk kembali, balikkan commit 0036 pada kedua aplikasi dan pustaka lalu uji ulang pasangan 0035.
