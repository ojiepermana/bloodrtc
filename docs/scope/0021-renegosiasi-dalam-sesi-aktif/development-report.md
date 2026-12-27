# Verifikasi 0021 · PASS

Astra 6.3 high terkonfirmasi dari metadata host untuk Developer dev21. Implementasi Blood terkoordinasi mengikuti rancangan yang sudah dicentang. Leader Astra menambahkan pemeriksaan ukuran rekaman SCTP, menulis tes dan menjalankan verifikasi. Sesi linear mengurutkan kiriman dan perubahan konfigurasi. Pembacaan terakhir status penutupan menentukan apakah revisi dapat diterbitkan.

| Kriteria | Perilaku | Hasil pengamatan | Perintah | Keluar |
| --- | --- | --- | --- | --- |
| AC-1 | Ubah Opus dan arah video | Peer membuka paket Opus 111 stereo lalu 109 mono, memeriksa byte dan urutan saat aktif, mendapat Disabled saat mati. Video PT 104 berhenti lalu pulih dengan RequestKeyframe. | `sh scripts/video-test.sh` | 0 |
| AC-2 | Pertahankan sesi | Enam revisi pada port dan SSRC yang sama. Uji penerima mencocokkan gambar dan dua arah pesan pada kanal input, termasuk pesan saat video dijeda. Nomor paket video yang dibuang tetap terpakai. | `sh scripts/video-test.sh` | 0 |
| AC-3 | Bekukan identitas | MID, PT, codec, profil, RTX, umpan balik, ekstensi, ICE, sidik dan peran yang berubah ditolak. PT RTX alternatif tidak mengganti 109. NACK saat jeda tidak memicu RTX. | `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 |
| AC-4 | Turunkan batas setelah ACK | Busy pada antrean dan jendela SCTP. Peer menerima 2.048 byte utuh. Setelah ACK batas 1.024 berlaku dan 1.025 menghasilkan TooLarge. Sesi video saja menjawab port nol. | `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 |
| AC-5 | Pertahankan versi lama | Baris fmtp yang membesar menghasilkan AnswerFailed tanpa mengubah antrean atau statistik. Revisi basi dan kiriman setelah persiapan menghasilkan Busy. Dua thread penutup menang sebelum publikasi, versi tetap 2. | `sh scripts/video-test.sh`, `blood test`, `sh scripts/session-test.sh` | 0 |

Uji runtime memakai dua peer melalui UDP lokal, DTLS, SRTP dan SCTP. Hasil akhir mencakup 133 tes Blood tanpa cache, 13 fixture sesi dan 20 fixture penerima. `blood check` lulus. `node scripts/browser-ipv4.mjs --dual --release` keluar 0 dengan empat PASS Chromium 161 pada loopback dan LAN IPv4 serta IPv6. Ini regresi koneksi awal. Renegosiasi diuji dengan peer Blood. Uji native scripts/sctp_test.c juga lulus.

Saat menulis tes, PT RTX disesuaikan dengan pilihan awal 109 dan peer memproses ACK sebelum membaca SRTP mentah. `blood lint` keluar 1 karena ekspor publik renegotiate hanya dipakai konsumen dan tes. Peringatan setter Tailscale dan saran ukuran VideoFrame sudah ada di baseline. Tidak ada aturan lint yang dimatikan.
* afbea9c40ddacceb16cac6de681ebd2cff44069f test(rtc): verify SRTP continuity and rollback across live revisions
* 17e69e800d9e135a896c85842c362997fb245327 feat(rtc): apply compatible offers atomically on the connected session
