# Verifikasi 0018

Tugas dual pada main, baseline `7a88848`. Sol 6.2 high mengimplementasikan [alamat](../../../address.blood), transport, ICE, SDP dan probe. Astra 6.3 medium menyesuaikan tes untuk Endpoint, menulis regresi dan menjalankan verifikasi langsung. Rancangan yang dicentang tetap berlaku.

| Kriteria | Perilaku yang dibuktikan | Pengamatan |
| --- | --- | --- |
| AC-1 | Kedua keluarga pada port yang sama | Satu jawaban mengirim STUN ke dua keluarga dari port sesi. Empat sesi Chromium terpisah menerima kandidat berurutan pada port itu. Setelah membatasi pilihan browser ke satu keluarga per percobaan, statistik mengonfirmasi tujuan dan port, dua frame AB, input dan pelepasan port. |
| AC-2 | Identitas berdasarkan byte dan port | Dua tujuan untuk 5000 dan 5001. Balasan dari 5001 menyisakan kedua pemeriksaan. Balasan dari 5000 mengonfirmasi sesi. Duplikat lokal tidak memakan kuota. |
| AC-3 | Cadangan IPv4 | Simulasi pada bind asli mencatat urutan 6 lalu 4. Hanya IPv6 menghasilkan NoAddress, lalu daftar campuran berhasil di port yang sama dengan satu IPv4. Dua kegagalan menghasilkan Io. |
| AC-4 | Penyaringan sebelum kuota | Dari 17 penerima UDP lokal hanya 16 pertama mendapat Binding Request setelah duplikat, nama, multicast, TCP, komponen dan port tidak sah disaring. Parser menggunakan IP numerik tanpa resolver. |

Pada macOS arm64 semua perintah berikut keluar 0. `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (122/122), `blood lint` (saran lama ukuran VideoFrame), `scripts/session-test.sh` (10/10), `scripts/video-test.sh` (19/19), `node scripts/browser-ipv4.mjs --dual` (4/4, Chromium 161.0.8219.4, ID `c3d706a7-bbdd-4c4e-935d-ea4c97ce286c`). Selama implementasi, inet_pton macOS menerima zona pada ::1%en0. Penolakan zona secara eksplisit dan tes regresi sudah lulus. LAN dan loopback memakai satu komputer. Kegagalan bind disuntikkan dalam paket uji terisolasi.

Verifikasi lulus. Kotak pengembangan, ketiga langkah dan verifikasi dicentang. Ulasan dan pengujian independen menyusul.
