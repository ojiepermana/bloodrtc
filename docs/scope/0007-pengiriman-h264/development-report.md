# Verifikasi pengiriman H.264

Astra 6.3 memeriksa jalur pengiriman di main sampai 4057b2c. Developer Sol 6.2 mengerjakan kode produksi sebagai tugas terkoordinasi. Astra menulis pengujian dan menghubungkan probe ke API publik. Rancangan yang sudah dicentang tetap berlaku.

| Kriteria | Bukti yang diamati |
| --- | --- |
| AC-1 | `blood test` memilih PT 108 dan profil 64001f. Mode 0, profil rusak dan PT lebih besar dengan skor sama tersisih. Preferensi H.265 berlaku sebelum jawaban. Penerima melihat PT 108 dan waktu 90000. |
| AC-2 | `./scripts/video-test.sh` mengirim melalui UDP loopback dengan dua sesi DTLS. AVCC yang kurang satu byte menyisakan antrean kosong dan nomor 65535. Muatan sah kedua format identik dengan sumber. |
| AC-3 | Penerima membuka SRTP dengan libsrtp. STAP-A dan tiga FU-A menghasilkan empat paket. Gabungan 1181 byte menghasilkan lima paket. SPS 1181 byte menghasilkan dua fragmen sebelum PPS dan gambar. |
| AC-4 | Penerima mencocokkan 2999 byte isi IDR dan header aslinya, SSRC, marker, batas 1180 serta urutan 65535, 0, 1. |
| Putar dan balas | `node scripts/browser-ipv4.mjs` lulus 30 skenario. Chromium 161 menampilkan merah lalu biru, dua frame terdekode dan balasan kanal input pada sesi aktif. Gambar biru 1280 × 720 memakai AVCC, SPS dan PPS dari encoder. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (65/65), kedua uji penerima dan `git diff --check` selesai dengan kode 0. Lint menyarankan menghapus Copy pada VideoFrame berukuran 72 byte. Copy dipertahankan agar kode pemanggil lama tetap berlaku. Buffer gambar dan parameter tetap dipinjam. Probe kini memilih H.264 secara eksplisit, sedangkan tes negosiasi juga memeriksa pilihan bawaan.

Mode release juga lulus 2/2 uji penerima dan 30/30 skenario Chromium pada probe akhir. Perintah `./scripts/video-test.sh --release --engine native` dan `node scripts/browser-ipv4.mjs --release` selesai dengan kode 0.

## Perbaikan cakupan

Astra menambahkan [BUG-001](bugs/BUG-001.md) dan [BUG-002](bugs/BUG-002.md). Sol memeriksa perhitungan dan menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native -k 0007` dengan hasil 4/4. Pengujian Blood tanpa cache lulus 67/67, penerima SRTP 2/2 dan `blood check` lulus. Semua kode keluar 0. Kode produksi dan probe tetap sama.
