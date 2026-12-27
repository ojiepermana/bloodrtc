# Ulasan terkini scope 0012, main, 2026-12-27

**Putusan: Approve.** Tidak ditemukan penghambat atau temuan major pada rentang yang ditinjau. Dua reproduksi BUG-001 yang tercatat sudah ditangani oleh perubahan terakhir.

**Peninjau** `gpt-6.1-terra` high. Penulis `gpt-6.3-astra` dan `gpt-6.2-sol`. **Cakupan** 21 berkas pada `main`, rentang `ebf923b..59e75ca`, termasuk kedua perbaikan BUG-001.

- [x] Ulasan independen AC-1 sampai AC-4 selesai dan disetujui.

## Bukti dan batas ulasan

* **AC-1.** Pasangan batas diterapkan bersama, termasuk normalisasi dan nilai nol yang mempertahankan batas sebelumnya. Tes memeriksa perubahan, statistik, callback dan penutupan.
* **AC-2.** Jalur aktivasi memakai RTT ICE yang diverifikasi, dan frame yang terlalu besar menurunkan kedua target internal serta target pacer. Laporan pengembangan mencatat pengujian peer IPv4 dengan RTT 0, 8, 9, 15 dan 20 ms, serta video tanpa TWCC.
* **AC-3.** Dekoder memeriksa status, delta dan padding sebelum mencocokkan kiriman. Pengujian mencakup perputaran, laporan parsial dan rusak, koreksi kehilangan, RTX, detail yang tertimpa, laporan lama dan kedua perbaikan BUG-001. `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0012 AC-3'` lulus 8 dari 8. Kasus tanpa acuan menahan laporan pertama, sedangkan kasus dengan acuan menggunakan waktu lokal yang berlalu untuk menolak laporan lama yang masih dapat dikenali.
* **AC-4.** Jejak uji memeriksa pertumbuhan antrean, perubahan rute, kehilangan, pemulihan dan perubahan laju pacer. Laporan pengembangan mencatat pengujian penerima terlindungi dan jalur tanpa TWCC.

TWCC tidak menyertakan generasi eksplisit. Setelah nomor dipakai kembali, laporan lama dan baru yang menghasilkan observasi sama tidak selalu dapat dibedakan. Perbaikan memakai acuan dan waktu lokal yang tersedia, serta dapat mengabaikan laporan yang sah ketika waktunya ambigu. Pengujian yang lulus menunjukkan kasus yang disebut di atas, bukan bukti bahwa setiap kemungkinan laporan tertunda dapat dibedakan.

`git diff --check ebf923b..59e75ca` lulus. Hasil pemeriksaan penuh dan penerima berasal dari [laporan pengembangan](development-report.md), bukan dijalankan ulang dalam ulasan ini.

---

## Riwayat ulasan sebelumnya

# Ulasan terkini scope 0012, main, 2026-12-27

**Putusan: Blocked.** Satu penghambat AC-3 masih terbuka. Perbaikan BUG-001 menutup skenario yang diuji, tetapi belum menangani saat belum ada acuan laporan sebelum nomor jaringan dipakai kembali.

**Peninjau** `gpt-6.1-terra` high. Penulis `gpt-6.3-astra` dan `gpt-6.2-sol`. **Cakupan** 21 berkas pada `main`, rentang `ebf923b..d988781`, termasuk perbaikan BUG-001.

## Penghambat

### Generasi tetap ambigu ketika belum ada acuan, `twcc.blood:27`

**Masalah.** Kirim nomor 1, jangan terima laporan TWCC apa pun, lalu kirim nomor 65.537 yang memakai nomor jaringan 1. `sent_mask` mengenali pemakaian ulang, tetapi `last_ref` masih kosong sehingga `prior_ref` diisi `std.i64.MIN`. Laporan pertama yang terlambat untuk nomor 1 lama akan lolos pemeriksaan di `twcc.blood:97`, karena acuan pertamanya bernilai nol dan lebih besar daripada nilai minimum tersebut. `match_delivery` kemudian menandai 65.537 sebagai diterima dan memasangkan ukuran serta waktu kirim barunya dengan laporan lama. Laporan sebenarnya untuk 65.537 tidak lagi dihitung.

**Dampak.** Ini melanggar AC-3 dan persyaratan mengabaikan generasi ambigu. Estimator dapat mengakui byte yang belum tiba dan mengambil sampel waktu yang salah, sehingga target dan laju kirim dapat berubah berdasarkan laporan lama.

**Saran.** Pertahankan keadaan ambigu ketika nomor dipakai ulang tanpa acuan yang cukup, dan jangan mengakui generasi berdasarkan laporan yang tidak dapat dibedakan. Tambahkan uji ketika tidak ada laporan sama sekali sebelum perputaran penuh, dan periksa penghitung, byte, waktu serta target. Uji juga laporan lama yang acuannya lebih maju daripada acuan terakhir yang diketahui saat pengiriman baru, karena acuan terakhir saja tidak membuktikan waktu laporan yang tertunda.

## Bukti dan cakupan

* **AC-1.** Batas diterapkan sebagai pasangan, statistik dan callback memakai target yang sama. Tes mencakup normalisasi dan perubahan batas.
* **AC-2.** Kode menghubungkan RTT ICE yang terverifikasi dengan aktivasi dan menurunkan target saat frame terlalu besar. Laporan pengembangan mencatat pengujian peer IPv4 dan keadaan tanpa TWCC.
* **AC-3.** Dekoder memvalidasi laporan sebelum pemrosesan. `BLOOD_NO_VERDICT_CACHE=1 blood test -k 'late overlapping'` lulus 1 dari 1 pada sumber ini. Namun kedua variasi tes menerima laporan nomor 2 sebelum nomor 65.537 dikirim, sehingga tidak mencakup keadaan `last_ref` kosong. Temuan di atas berdasarkan penelusuran kode, belum direproduksi dengan tes baru dalam ulasan ini.
* **AC-4.** Tes dan laporan pengembangan mencakup antrean bertambah, kehilangan, pemulihan serta pengaruh pada pacer. Tidak ada temuan tambahan pada peninjauan jalur ini.

`git diff --check ebf923b..d988781` lulus. Riwayat di bawah adalah ulasan sebelumnya dan bukan putusan terkini.

---

## Riwayat ulasan sebelumnya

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
