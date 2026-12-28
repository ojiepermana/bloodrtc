# Ulasan 0030, main, 2026-12-28

**Peninjau** Astra (gpt-6.3-astra), subagen independen. Sol (gpt-6.2-sol) menulis kode dan tes. Koordinator Astra menyusun spesifikasi dan laporan verifikasi.

**Cakupan** Seluruh 26 berkas sebelum commit terhadap `aea741e357c058abdc9420176d8904193c09b43e` pada main. Tree `fc7aeb427fe8e442e9e4ceb6c4d0dd8c861e1c1e`. Tidak ada perubahan di luar indeks. Satu-satunya berkas yang belum terdaftar adalah laporan ulasan pertama di jalur ini.

**Verdict** Approve

## Ringkasan

Viewer meminta satu kanal setelah Connected dan menunggu konfirmasi pada aliran yang dipilih sebelum mengirim pilihan. Host menerapkan pilihan dan mengembalikan nomor yang sama. Kedua temuan sebelumnya sudah ditangani dan pemeriksaan ulang seluruh perubahan tidak menemukan masalah baru.

## Kekuatan

* Pemisahan status Peer dan pembukaan lokal mempertahankan perilaku pengirim. Reset dan akhir asosiasi menghapus pesan tertunda dan mencegah ACK lama mengaktifkan kanal kembali.
* Hanya Viewer yang menerima nomor dari skrip. Kedua aplikasi menggunakan API publik RTC, bertukar SDP melalui direktori privat dan melaporkan nilai yang dapat dicocokkan secara terpisah.

## Cakupan uji

Saya menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0030` dan seluruh 10 tes lulus. Tes mencakup pembukaan kanal, ACK dini dan salah, batas ukuran dan kapasitas, reset serta validasi pesan aplikasi. Pemeriksaan `git diff --cached --check aea741e` dan `sh -n` untuk kedua skrip lulus. Bukti penutupan dan pelepasan port, dua proses serta regresi Chromium pada macOS mengacu pada [laporan verifikasi](development-report.md).

## Pemeriksaan ulang temuan

* **Major selesai.** Di `packages/rtc/receiver_transport_tests.blood:435–465`, tes menahan paket pertama pada SID 0 dan memasukkan ACK berikutnya. Saat belum ada pesan yang dapat dibaca, tes memeriksa bahwa SCTP masih menyimpan data dan status tetap Requested. Setelah dua pesan awal dibaca dan diabaikan, OPEN masuk antrean. Hanya ACK baru dari Host yang memicu ChannelOpened. Duplikat diabaikan.
* **Minor selesai.** Di `docs/specs/index.md:3–9`, 27 Accepted, 1 In Progress dan 1 Proposed cocok dengan 29 baris tabel untuk 0002 sampai 0030.

## Riwayat ulasan pertama

**Peninjau** gpt-6.3-astra, subagen independen. Sol (gpt-6.2-sol) menulis kode dan tes. Astra menyusun spesifikasi dan bukti verifikasi.

**Cakupan** Seluruh 26 berkas sebelum commit terhadap `aea741e357c058abdc9420176d8904193c09b43e` pada main. Tree `963495b04ca76a77cb85fb2c47d35e2c443fbba9`. Inventaris awal tidak menunjukkan perubahan di luar indeks atau berkas baru yang belum terdaftar.

**Putusan awal** Changes requested

### Ringkasan awal

Viewer meminta satu kanal setelah Connected. Host menerapkan pilihan dan mengembalikan nomornya melalui sesi IPv4 yang sama. Pemisahan peran sesuai Plan 07. Satu cabang yang mencegah ACK lama membuka kanal belum diuji dan ringkasan jumlah spesifikasi perlu diselaraskan.

### Major saat ulasan pertama

#### 🟠 ACK dini yang tertahan oleh celah TSN belum diuji, `packages/rtc/receiver_transport_tests.blood:404–411`

**Masalah** `move_records` menyerahkan kedua pesan berurutan. Saat `Rtc.message` akhirnya mengembalikan nol, kedua pesan sudah dibaca. Akibatnya pemeriksaan `Rtc.buffered` di `packages/rtc/datachannel.blood:13` dan `packages/rtc/native/sctp.c:899–903` tidak pernah diuji pada kondisi ada data yang belum bisa dibaca.

**Dampak** Jika pemeriksaan itu hilang, tes tetap lulus meski ACK yang diterima sebelum OPEN bisa membuka kanal sesudah paket pendahulunya tiba. AC-1 dan AC-2 mensyaratkan penolakan ACK dini.

**Saran** Pada asosiasi nyata, tahan pesan pertama dan serahkan ACK berikutnya lebih dahulu pada SID yang sama. Minta pembukaan dan periksa bahwa status tetap Requested. Lepaskan pesan pertama, periksa kedua pesan lama diabaikan, lalu buktikan hanya ACK baru setelah OPEN yang menghasilkan satu ChannelOpened.

### Minor saat ulasan pertama

#### 🟡 Jumlah spesifikasi belum mengikuti tabel, `docs/specs/index.md:3–9`

**Masalah** Baris 45 menambahkan 0030. Tabel sekarang mencakup 29 spesifikasi, sedangkan ringkasan dan rincian status masih berjumlah 28.

**Dampak** Pembaca mendapat dua jumlah berbeda untuk rilis yang sama.

**Saran** Sesuaikan kedua angka dan hitungan Accepted ketika menutup scope 0030.

### Kekuatan saat ulasan pertama

* Status Peer menjaga jalur pembukaan pengirim. Receiver baru menerima balasan biner pada SID yang telah dikonfirmasi.
* Uji dua proses mengirim nomor hanya ke Viewer, kemudian mencocokkan hasil kedua aplikasi. Uji sesi memeriksa pelepasan kedua port pada tiga tahap penutupan.

### Cakupan uji saat ulasan pertama

Saya memeriksa tes ukuran, kapasitas, pembukaan ganda, reset, penutupan, validasi pilihan dan konfirmasi, serta bukti regresi pengirim pada macOS di laporan verifikasi. Pemeriksaan `git diff --cached --check aea741e` dan `sh -n` pada kedua skrip lulus. Hasil eksekusi Blood dan Chromium mengacu pada verifikasi Astra. Celah cakupan AC-1 dan AC-2 dijelaskan di atas.
