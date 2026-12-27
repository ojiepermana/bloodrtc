# Ulasan independen 0019

* [x] Perubahan b09540e sampai 6bad4fc disetujui setelah ketiga temuan diperbaiki dan diverifikasi.

Tugas migration pada main. Penulis produksi Sol 6.2 high dan penulis tes Astra 6.3 medium. Keempat reviewer baca saja menggunakan Terra 6.1 high menurut turn_context Codex. Nama Astra dalam jawaban mereka tidak sesuai dengan metadata host. Pemimpin mencatat hasil di sini. [Bukti verifikasi](development-report.md) mencakup kedua arah migrasi melalui Chromium.

| Reviewer | Revisi | Temuan dan hasil |
| --- | --- | --- |
| review19 | d67dcc3 | [BUG-001](bugs/BUG-001.md), dampak besar. Header DTLS dapat mengunci tujuan sebelum Hello diterima. Perbaikan 5d396f1 memisahkan fragmen dan memvalidasi Hello. |
| rereview19 | 5d396f1 | BUG-001 selesai. [BUG-002](bugs/BUG-002.md) menghalangi klien yang menerima HelloVerifyRequest. Keadaan OpenSSL tetap 13 meski keluaran berubah dari 208 menjadi 209 byte. Perbaikan 1c2d57a mengenali keluaran baru. |
| review19cookie | 1c2d57a | Pertukaran cookie oleh calon terverifikasi lulus. [BUG-003](bugs/BUG-003.md), dampak besar. ServerHello dan Certificate dalam satu record ditolak. Perbaikan 6bad4fc mempertahankan kedua pesan untuk klien. |
| review19record | 6bad4fc | Menyetujui 14 berkas tanpa temuan tersisa. Enam tes migrasi dan sebelas tes sesi lulus, termasuk pertukaran cookie, record gabungan dan fragmen terbalik. |

Reviewer terakhir menjalankan `blood test -k 0019` dan `scripts/session-test.sh`. Kedua perintah keluar 0. Bukti browser ditinjau dari laporan pengembangan. Pengujian independen berikutnya memeriksa sumber yang sama.
