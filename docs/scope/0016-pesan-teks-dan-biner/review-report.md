# Ulasan scope 0016, main, 2026-12-27

**Peninjau** Sol 6.2 high, subagen independen `review16b`. Astra 6.3 menulis implementasi dan tes.

**Cakupan** 15 berkas pada `main` terhadap `origin/main`, rentang `5596918..8dbeaff`.

**Putusan** Approve (PASS). Semua kriteria AC-1 sampai AC-4 lulus ulasan.

## Ringkasan

Uji baru di `scripts/video-test.sh:160` menutup [temuan pertama](bugs/BUG-001.md). Selama tiga panggilan `poll`, penyedia uji menolak pesan biner 1.025 byte dan tetap mengizinkan pengiriman penanda pendek. Kedua entri beserta isinya tetap utuh dan penerima belum mendapat penanda. Sesudah tekanan dilepas, penerima mendapat isi biner lalu teks `end`, masing-masing satu kali, dan antrean pengirim kosong.

## Kekuatan

* `datachannel.blood:18` memeriksa ukuran, kesiapan serta ruang deskripsi dan byte sebelum menyalin isi. Sesi menyimpan kanal tujuan bersama salinan itu.
* `scripts/sctp_test.c:137` memeriksa reservasi dua fragmen ketika satu slot tersisa. Uji penerima melengkapi bukti ini dengan memeriksa posisi baca antrean sesi saat penyedia menolak kiriman.

## Cakupan pengujian

Saya menjalankan `git diff --check 5596918..8dbeaff`, `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0016` (2/2), `.blood/sctp_test` dan `scripts/video-test.sh` (18/18). Semuanya selesai dengan kode 0. Enam skenario Chromium dan hasil Main 10 berasal dari [laporan pengembangan](development-report.md).

* **AC-1.** Chromium memeriksa jenis kedua pesan kosong, teks UTF-8 dan biner berisi nol. Uji dua sesi memeriksa isi serta urutan empat panggilan balik.
* **AC-2.** Uji SDP mencakup atribut absen, 1.024, nol, 300.000 dan luapan. Penerima membuang pesan 262.145 byte dan menerima pesan sah berikutnya.
* **AC-3.** Uji native memeriksa 80 fragmen, satu nomor pesan, urutan TSN dan penanda berikutnya. Perubahan PPID di tengah rakitan menyebabkan penolakan. Uji ulang di atas memeriksa percobaan ulang saat slot terbatas.
* **AC-4.** Uji sesi memeriksa urutan galat ukuran, kesiapan dan penutupan. Chromium mengembalikan tepat 32 pesan kosong dan dua pesan 256 KiB pada dua percobaan terpisah setelah kiriman tambahan menghasilkan `QueueFull`.

- [x] Ulasan independen AC-1 sampai AC-4 lulus.
