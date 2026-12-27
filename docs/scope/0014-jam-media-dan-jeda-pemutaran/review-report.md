# Ulasan scope 0014, main, 2026-12-27

**Peninjau** Sol, subagen independen `review14`. Penulis implementasi dan tes memakai `gpt-6.3-astra`.

**Cakupan** 17 berkas di `main` pada rentang `0f26ef7..e1f5f07`. Indeks dan pohon kerja bersih saat inventarisasi.

**Putusan** Approve with nits (PASS).

## Ringkasan

Sesi memproyeksikan dua jam RTP dari satu waktu tangkap dan menyediakan jalur cadangan per sumber. Penerima memeriksa nilai laporan serta byte ekstensi pada jaringan lokal. Ada satu kasus batas saat ICE mengukur RTT nol sesudah sampel positif.

## Minor

### Sampel ICE nol dapat menghapus RTT positif terakhir, `ice.blood:312`

**Masalah.** Misalnya, setelah sesi menerima RR, balasan ICE dengan RTT 12 ms mengosongkan sampel RR di `ice.blood:314`. Jika pemeriksaan berikutnya selesai dalam milidetik yang sama, pengirim menimpa 12 dengan 0. Akibatnya, `session.blood:211` mengembalikan 0 meski `README.md:100` menyebut sampel positif terbaru.

**Dampak.** Saat jaringan kembali sehat, `bitrate.blood:90` dapat mempertahankan batas tinggi sampai ada sampel positif lain. Kasus ini terutama memengaruhi jalur lokal dengan RTT di bawah satu milidetik.

**Saran.** Anda bisa mempertahankan sampel positif terakhir saat pemeriksaan ICE menghasilkan nol. Tes dengan urutan RR, ICE 12 ms, lalu ICE 0 ms dapat memeriksa statistik dan pemulihan ke 2 unit setelah gangguan mereda selama lebih dari tiga detik.

## Kekuatan dan cakupan pengujian

* **AC-1.** `media.blood:123` menetapkan kedua acuan sekaligus. Sisa pecahan tick mencegah pembulatan ganda. Penerima membaca 90 dan 48 tick pada 1 ms untuk acuan nol dan 999.999 ns.
* **AC-2.** `media.blood:129` memakai waktu kiriman sukses terakhir saat acuan ada di masa depan atau belum diatur. Setelah kalender bergeser sepuluh detik, RTP video dan audio tetap 99.000 dan 52.800 saat NTP berubah.
* **AC-3.** `video.blood:279` memilih satu batas untuk seluruh frame. Penerima memeriksa ID 5, header tanpa ekstensi, dan batas 13 unit pada RTT 10 ms, antrean 40 ms serta kehilangan 2 persen.
* **AC-4.** Pengujian mengukur perubahan 35 menjadi 0 pada umur audio 2.000 dan 2.001 ms. Pengujian juga memeriksa pemulihan dari PLI, FIR dan NACK berisi empat nomor berbeda. Urutan pergantian sampel RR dan ICE di atas belum tercakup.

Saya menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0014` dengan 3 dari 3 tes lulus dan `scripts/video-test.sh` dengan 15 dari 15 tes lulus. `git diff --check origin/main..HEAD` lulus. [Laporan pengembangan](development-report.md) memuat hasil pengujian Main10 dan rangkaian lengkap.

- [x] Ulasan independen AC-1 sampai AC-4 selesai. Temuan minor dapat ditindaklanjuti setelah integrasi.

## Ulasan akhir perbaikan BUG-001

**Putusan akhir** Approve (PASS). Sol meninjau empat berkas pada `2826e45..9faf42a` dan menelusuri integrasi RTT pada `0f26ef7..9faf42a`. Temuan minor awal sudah selesai. Semua tingkat keparahan mencatat nol temuan terbuka.

Di `ice.blood:313`, hanya pengukuran positif yang mengganti RTT dan menghapus sampel RR. Balasan sah dalam milidetik yang sama tetap memperpanjang persetujuan 30 detik. Dengan begitu, `session.blood:211` masih menyediakan RTT positif terakhir untuk pemulihan di `bitrate.blood:89`.

Tes di `media_clock_tests.blood:73` memeriksa bahwa ICE 12 ms menggantikan RR 60 ms. Saat antrean 40 ms reda dan pembaruan ICE menghasilkan nol, RTT tetap 12 ms. Setelah lebih dari tiga detik, batas turun dari 14 menjadi 2 unit. [Catatan regresi](bugs/BUG-001.md) mencatat kegagalan sebelum perbaikan dan hasil lulus sesudahnya. [Verifikasi pengembang](development-report.md) mencatat 113 tes Blood dan 16 tes penerima lulus. Saya memeriksa alur tersebut dan `git diff --check 0f26ef7..9faf42a` lulus.

- [x] Ulasan independen perbaikan BUG-001 dan integrasi AC-4 lulus.
