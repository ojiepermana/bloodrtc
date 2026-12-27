# Ulasan scope 0015, main, 2026-12-27

**Peninjau** Sol 6.2, subagen independen `review15`. Astra 6.3 menulis implementasi dan tes.

**Cakupan** 15 berkas pada `main` terhadap `origin/main`, rentang `d3e4841..f5c401d`. Indeks dan pohon kerja bersih saat pemeriksaan awal.

**Putusan** Approve (PASS). Tidak ada temuan terbuka untuk AC-1 sampai AC-4.

## Ringkasan

Sesi melaporkan kesiapan SCTP dan tujuan balasan secara terpisah. Aplikasi baru menerima label setelah ACK masuk antrean. Saat peer menutup aliran terpilih, sesi menunggu OPEN baru dan transport menahan kiriman pada ID itu sampai reset arah keluar selesai.

## Kekuatan dan cakupan pengujian

* **AC-1.** `native/sctp.c:102` mengatur kedua peran. Tes penerima membuang INIT_ACK dan COOKIE_ACK pertama. Saya juga menahan COOKIE_ACK pada pasangan native dengan jam uji di `scripts/sctp_test.c`. Setelah waktu pulang pergi INIT 150 ms, COOKIE_ECHO diulang pada selang 200, 400, 800 dan 1.000 ms.
* **AC-2.** `datachannel.blood:12` memeriksa panjang, jenis, parameter dan UTF-8. Tes loopback di `transport_tests.blood:396` memeriksa penolakan, duplikat dan label 145 byte. Tes tekanan ACK di `scripts/video-test.sh:159` memeriksa satu publikasi label awal setelah antrean kembali tersedia.
* **AC-3.** `datachannel.blood:37` mendahulukan `input`. Skenario Chromium memeriksa kanal penerima empat balasan, termasuk penggunaan ulang ID setelah reset. Pada pasangan native, saya mengamati SACK langsung untuk empat pesan interaktif berturut-turut, penundaan pada kanal biasa dan SACK langsung saat kembali ke kanal interaktif.
* **AC-4.** `native/sctp.c:266` dan `datachannel.blood:104` menghentikan pengiriman baru serta memberi waktu untuk menyelesaikan SHUTDOWN. Penerima di `scripts/video-test.sh:178` memeriksa tag salah dan sah untuk ABORT serta SHUTDOWN, lalu memeriksa muatan video terautentikasi sesudah penutupan data.

Saya menjalankan `git diff --check d3e4841..f5c401d`, `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0015` (3/3) dan `.blood/sctp_test`. Ketiganya selesai dengan kode 0. Dua percobaan native tambahan di atas juga lulus dengan kode 0. Hasil Chromium dan penerima berasal dari [verifikasi pengembang](development-report.md). Pengujian independen tahap berikutnya masih perlu dijalankan.

- [x] Ulasan independen AC-1 sampai AC-4 lulus.
