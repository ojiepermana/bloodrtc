# Hasil 0027 pada macOS

**AC-1 sampai AC-4 lulus.** [Host macOS](../../../apps/desktop/host/README.md) memakai API publik [streamlyrtc 0.1.0](../../../packages/rtc/README.md). Chromium menerima dua gambar H.264, merah lalu biru, dan satu balasan pada kanal input. Host menolak kanal control. Port bebas sebelum proses keluar dalam kedua kasus.

[Verifikasi pengembangan](development-report.md) mencakup penyiapan native dari cache kosong, uji Host pada ekspor bersih dan perbandingan pengirim sebelum dan sesudah migrasi. Keempat program pengirim dan Host berhasil dibangun. Skrip sesi dan video baru juga lulus 15 dan 25 skenario pada arsip lama. [Uji akhir](test-report.md) mengulang pengujian pada pohon yang [disetujui reviewer](review-report.md), termasuk 139 tes di masing-masing lingkungan, 38 skenario Chromium pengirim dan build pengukuran kedua tata letak.

## Pelaksanaan dan batas

Astra memimpin dan menulis perubahan. Subagen Astra memeriksa arsitektur. Subagen Sol menjalankan verifikasi, diagnosis [BUG-001](bugs/BUG-001.md), ulasan independen dan tes akhir. Sesudah satu putaran perbaikan, reviewer baru menyetujui 66 berkas pada pohon `c03591c414b0772733b59a204ee3e082fe1ae788`. Penutupan menambahkan status, laporan dan graf.

Konsumen eksternal memakai salinan lokal dalam workspace sementara. Pengambilan paket dari Git, Viewer, penangkapan desktop, sesi tanpa alat regresi Python dan tolok ukur baru belum diuji pada tahap ini. Bukti hanya mencakup macOS arm64. Tidak ada perubahan pada bukti 0024 sampai 0026.

Migrasi, uji, petunjuk dan graf dikirim dalam satu commit scope 0027 pada main sesuai instruksi, tanpa PR. Untuk kembali ke tata letak sebelumnya, balikkan commit tersebut sebagai satu kesatuan, siapkan kembali dependensi di akar dan ulangi pengujian terhadap basis `4e3d0c0`.
