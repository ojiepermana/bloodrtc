# Ulasan scope 0012, main, 2026-12-27

**Peninjau** `gpt-6.2-sol` high. `gpt-6.3-astra` menulis implementasi dan pengujian.

**Cakupan** 19 berkas pada `main`, rentang `ebf923b..cb0a07b`.

**Putusan** Blocked. Satu pelanggaran AC-3 masih terbuka.

## Penghambat

### Laporan lama dapat mengakui kiriman baru, `twcc.blood:23` dan `twcc.blood:93`

**Bukti dari penelusuran kode**. Kirim nomor 1 dan 2. Terima laporan untuk nomor 2 dengan acuan 11. Tunda laporan nomor 1 dengan acuan 10 sampai pengirim mengirim nomor 65.537. Nomor itu memakai angka 1 di jaringan. Bila slot 1 belum pernah menerima laporan, `prior_ref` tetap `std.i64.MIN`. Perhitungan usia memberi nol. Walaupun `twcc_reference` menempatkan laporan lama 64 ms sebelum acuan nomor 2, pemeriksaan di baris 93 meloloskannya.

**Dampak**. Baris 103 sampai 106 menandai kiriman 65.537 sebagai diterima. Baris 140 sampai 144 memasangkan waktu kedatangan lama dengan ukuran dan waktu kirim baru. Laporan sah untuk 65.537 kemudian ditolak karena kiriman sudah berstatus `Received`.

**Tindak lanjut**. Perlu perbaikan sebelum integrasi. Periksa generasi terhadap acuan waktu yang diketahui untuk kiriman di sekitarnya. Abaikan laporan yang ambigu sebelum memperbarui slot. Tambahkan uji dengan laporan pertama nomor 1 tertunda satu putaran penuh dan acuan nomor 2 sudah maju. Periksa bahwa penghitung, byte, waktu dan target tetap sama sampai laporan baru yang sah diterima sekali.

## Cakupan dan kekuatan pengujian

* **AC-1**. `bwe_tests.blood` dan `session_tests.blood` memeriksa normalisasi batas, perubahan melalui pemilik sesi, statistik di dalam callback dan hasil `Closed`.
* **AC-2**. `scripts/video-test.sh` memeriksa RTT 0, 8, 9, 15 dan 20 ms dengan peer IPv4. Tanpa TWCC, pengujian memeriksa perubahan target menjadi 12, 6 dan 4,5 Mbps serta penerimaan video.
* **AC-3**. Dekoder memeriksa seluruh delta sebelum mengubah penghitung. Pengujian mencakup RTX, laporan parsial, koreksi kehilangan dan perputaran nomor. Uji di `bwe_tests.blood:223` mengirim ulang laporan yang sudah diterima sebelumnya. Kasus laporan pertama yang tertunda masih terbuka.
* **AC-4**. Pengujian menelusuri pertumbuhan antrean, pergeseran rute, pemulihan dan kehilangan. Peer memeriksa laju pacer serta jumlah callback saat laporan berulang.

Ulasan ini memakai diff, kode, pengujian dan [bukti eksekusi](development-report.md). Peninjau menelusuri kasus penghambat secara statis. `git diff --check ebf923b..cb0a07b` lulus.
