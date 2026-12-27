# Ulasan independen 0020

Terra 6.1 high (review20, dikonfirmasi lewat turn_context Codex) menyetujui seluruh 11 berkas pada dc83623..8b859d2. Sol 6.2 menulis implementasi dan Astra 6.3 menulis tes. Tidak ada temuan pada semua tingkat keparahan.

Reviewer memeriksa normalisasi IPv4 terpetakan di SDP dan UDP, penyaringan sebelum kuota dan pemisahan paket, pemeriksaan STUN, promosi jalur, tujuan DTLS alternatif dan tenggat jalur aktif. Uji penyedia terisolasi menghitung panggilan sendto ke jalur terlarang dan mengharuskan hasil nol. Sidik salah dan tenggat persetujuan tetap diuji. Bukti [verifikasi](development-report.md) ditinjau tanpa menjalankan ulang tes. Pengujian independen menyusul.
