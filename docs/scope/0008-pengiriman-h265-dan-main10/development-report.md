# Verifikasi pengiriman HEVC

Sol 6.2 high mengerjakan sesi, SDP dan pemaket. Astra 6.3 menulis tes dan probe. Metadata sesi Codex mengonfirmasi kedua model. Basis main bb51345, tugas hevc. Rancangan diadopsi. Semua perintah berikut keluar dengan kode 0 pada macOS arm64.

* `blood check` dan `blood lint` lulus. Saran ukuran VideoFrame 72 byte tetap ada. Setelah lint awal melaporkan setter belum terhubung, probe mengaktifkan preferensi Main10 bersama H.264 untuk menguji prioritas codec.
* `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus 70/70. AC-1 dan AC-2 memilih PT 110 profil 2 dengan RTX 111 di SDP dan statistik, lalu PT 108, profil absen, H.264 atau NoVideo sesuai tawaran. Perubahan setelah jawaban ditolak. AC-3 dan AC-4 menolak HVCC terpotong serta VPS cacat tanpa mengubah antrean. Tepat 2048 paket diterima saat antrean kosong.
* `./scripts/video-test.sh --main10` lulus 4/4. AC-3 dan AC-4 membuka SRTP melalui IPv4. Pada P 1168 kedua format menghasilkan AP, dua FU dengan isi 1165 dan 3 byte, lalu NAL penutup dengan marker. Waktu 90000, PT 110 dan SSRC diperiksa pada tiap paket. VPS 1168 byte dikirim sendiri dan VPS 1170 byte dipecah. Urutan pembacaan fixture diperbaiki agar memeriksa semua paket sesuai urutan kirim.
* AC-1 dan AC-4 memakai libx265 dan PyAV 18.1.1. Dekoder hanya membaca parameter dan gambar dari penerima. Hasil aktual `PT 110, Main 10, yuv420p10le, 128x96, Y=513`. Uji ini tidak mengukur dukungan HEVC browser.

## Tindak lanjut ulasan

[BUG-001](bugs/BUG-001.md) dan [BUG-002](bugs/BUG-002.md) mendapat tes tambahan dari Astra. Sol 6.2 medium memeriksa perubahan dan menjalankan `blood test -k 0008` dan `./scripts/video-test.sh --main10`. Keduanya lulus 4/4 dengan kode 0. Astra mengulang pemeriksaan, lint, 71 tes Blood dan empat tes penerima. Semua lulus. Byte header AP kedua bernilai 18 dan fmtp yang valid dinormalisasi.
