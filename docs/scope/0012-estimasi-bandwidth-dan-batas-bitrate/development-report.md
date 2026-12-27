# Verifikasi 0012 · Estimasi bandwidth dan batas bitrate

Tugas bwe pada main, basis `ebf923b`. Rancangan mengikuti [spesifikasi 0012](../../specs/0012-estimasi-bandwidth-dan-batas-bitrate.md). Metadata Codex mengonfirmasi Astra 6.3 high untuk implementasi terkoordinasi dan Astra 6.3 medium untuk Leader yang menulis tes serta memeriksa sesi IPv4.

| Kriteria | Bukti yang diamati |
| --- | --- |
| AC-1 | [Tes aplikasi](../../../bwe_tests.blood) menerapkan pasangan sebelum jawaban, mempertahankan sisi bernilai nol saat pembaruan dan menerima `Closed` setelah penutupan. Minimum 800 kbps dengan maksimum 500 kbps menghasilkan 800 kbps. Pembaruan berikutnya menaikkan target ke 5 Mbps. Kedua statistik mengikuti nilai callback. |
| AC-2 | [Peer IPv4](../../../scripts/video-test.sh) memakai jam terkendali saat menyerahkan jawaban STUN terverifikasi. RTT 0, 8, 15 dan 20 ms menghasilkan 4, 12, 10 dan 4 Mbps. Pada maksimum 30 Mbps dan RTT 9 ms, target 18 Mbps. Tanpa TWCC, callback mendahului Connected, batas 6 Mbps memberi 1.875 byte/ms, lalu 2.049 paket menurunkan target ke 4,5 Mbps. Peer membuka video nomor 72. |
| AC-3 | Peer menerima tiga paket asli dan tiga RTX. Dua laporan dengan indeks SRTCP berbeda mengakui 198 byte sekali. Urutan 65.534 sampai 1 mencakup delta 50 ms dan negatif 1 ms, status tanpa waktu, perputaran acuan 64 ms, koreksi kehilangan dan pengulangan. Empat paket mengakui 406 byte. Setelah satu putaran penuh, laporan lama untuk nomor 1 tidak mengakui nomor 65.537. Delta terpotong, panjang rangkaian dan padding yang salah tidak mengubah penghitung atau acuan. |
| AC-4 | Jejak 20, 35 dan 60 putaran dari [acuan](../../../tailrtc/tests/test_bwe.c) mengakui 700 paket dan 840.000 byte. Target naik di jalur bersih, turun bersama laju pacer saat antrean tumbuh dan naik kembali setelah pulih. Kenaikan 2 ms tiap 50 ms menghasilkan antrean minimal 180 ms. Pergeseran rute sekitar 80 ms menetap dalam 5 ms dari acuan baru. Dua kelompok 20 paket dengan laporan kehilangan terproteksi dan satu pengulangan menghasilkan satu callback penurunan. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (101/101), `scripts/video-test.sh --main10` (12/12, Y=513), kompilasi serta eksekusi `scripts/transport_test.c` (5/5) dan program C `test_bwe` keluar 0. Lint mempertahankan saran lama untuk ukuran VideoFrame. Tes yang dahulu mengharapkan penolakan pasangan terbalik mengikuti normalisasi AC-1. Dua tes antrean membatasi maksimum ke 4 Mbps agar kredit tetap sesuai skenario meski RTT positif.

Chromium diuji kembali pada tahap uji independen karena perubahan terakhir menambahkan pemeriksaan generasi nomor TWCC. Verifikasi utama di atas memakai sumber sesudah perubahan itu. Di scope, tahap pengembangan beserta tiga langkah dan verifikasi dicentang.

## Pemeriksaan setelah perbaikan

[BUG-001](bugs/BUG-001.md) mengungkap kasus laporan pertama yang terlambat setelah satu putaran penuh. Sol 6.2 high memperbaiki pencocokan generasi. Astra 6.3 high memeriksa ulang reproduksi. Pada sumber terintegrasi, `blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (103/103), `scripts/video-test.sh --main10` (12/12) dan transport (5/5) lulus. Laporan lama mempertahankan 300 byte hingga laporan baru mengakui tambahan 800 byte.

Setelah peninjauan kedua, pengujian tambahan mencakup nomor yang dipakai kembali tanpa acuan dan laporan lama dengan acuan sedikit lebih baru setelah jeda panjang. Kedua kasus gagal sebelum perbaikan dan lulus sesudahnya. Pemeriksaan Blood, lint, 105/105 tes tanpa cache, 12/12 tes penerima dan 5/5 tes transport berhasil di sumber yang sama.
