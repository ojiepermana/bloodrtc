# Hasil 0034 pada macOS arm64

**AC-1 sampai AC-5 lulus.** Receiver Blood menunggu paket yang datang tidak berurutan hingga 500 ms. [Statistik](../../../packages/rtc/README.md) memisahkan kedaluwarsa, kapasitas, penggantian, isi rusak dan gambar terputus. Viewer desktop terus memproses input sambil menunggu decoder siap.

Astra memimpin dari basis `9f2137c` di main. Sol mengimplementasikan antrean, penyerahan frame ke Viewer dan pengujian. [Verifikasi](development-report.md) mencatat kegagalan sesekali pada tes lama 0004, 0005 dan 0011. Penyebabnya belum diketahui. Ketiganya lulus saat diulang dan pada rangkaian akhir tanpa perubahan pada pengirim.

[Ulasan independen](review-report.md) menemukan masalah pada ekor gambar yang sudah dibuang, penghitungan tenggat dan fragmen dengan waktu RTP mundur. Sol memperbaiki semuanya dan menambah tes regresi. Peninjau keempat menyetujui seluruh diff dengan satu saran pengujian.

[Tes akhir](test-report.md) pada pohon `2691b0adfe4de85567478891fc212c9f6f18abe8` lulus 192/192 di workspace, 184/184 di paket, 38/38 pada Chromium IPv4 dan 2/2 pada Host. Pilihan 17 terkonfirmasi selama jeda 709 ms dan terlihat pada piksel setelahnya. Kasus tambahan peninjau lulus di salinan terpisah.

Pengujian memakai IPv4 lokal pada satu Mac. Jeda dibuat dengan menahan pengambilan frame oleh aplikasi. Angka ini tidak mengukur latensi decoder fisik. Awal aliran diasumsikan pada batas gambar. Saat kapasitas terlampaui, seluruh antrean yang terdampak dilepas. Tidak ada perubahan SDP, pengirim atau dukungan baru untuk pengiriman ulang.

Satu commit untuk tugas queue pada main tanpa PR. Setelah tes, hanya laporan, indeks dokumen, status dan graf yang diperbarui. Untuk kembali ke perilaku 0033, balikkan commit 0034 lalu jalankan kembali uji desktop.
