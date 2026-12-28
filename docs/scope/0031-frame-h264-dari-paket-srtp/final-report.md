# Hasil 0031 di macOS arm64

**AC-1 sampai AC-5 lulus.** Dalam dua sesi IPv4 lokal, Viewer mencocokkan SPS, PPS dan IDR merah dari Host. Pilihan 17 menghasilkan gambar P biru dan 42 menghasilkan hijau. Nomor balasan dan byte gambar cocok pada sesi masing-masing. Hanya SDP yang melewati direktori privat.

Astra memimpin dan menulis spesifikasi dengan pemeriksaan arsitektur Astra dan pemeriksaan silang Sol. Sol mengimplementasikan penerimaan dan tes. [Verifikasi](development-report.md) mencakup dekode terpisah untuk memeriksa warna acuan dan [perbaikan adapter uji](bugs/BUG-001.md). Sesudah Sol menambahkan tiga tes, peninjau Astra baru [menyetujui seluruh diff](review-report.md) terhadap `a6237d2`.

[Tester Sol](test-report.md) menguji tree yang sama, `3245d733c81b8cea031ad75e5ce767494793ca74`. Lulus 173 tes workspace, 169 tes paket dan klien eksternal, 19 tes sesi, 27 tes video, 28 tes varian Main10, dua skenario Host dan 38 skenario Chromium pengirim. Perubahan penutup terbatas pada laporan, status, indeks dan graf.

Pengiriman memakai satu commit untuk tugas frames pada main tanpa PR. Untuk kembali ke 0030, balikkan commit 0031 dan ulangi regresi pengirim.

Viewer membandingkan byte terenkode dan metadata. Dekode dan tampilan di aplikasi menunggu 0032. Profil berurutan mengasumsikan sesi dimulai pada batas gambar. RTP tidak selalu dapat menunjukkan hilangnya prefiks pertama. [API penerima](../../../packages/rtc/README.md) hanya menyimpan hasil lengkap terbaru dan membuang hasil yang tidak diambil dalam 500 ms.
