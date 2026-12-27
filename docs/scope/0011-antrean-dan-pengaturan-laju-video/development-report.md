# Verifikasi 0011 · Antrean video

Tugas pacer pada main dari 8b8079d. Codex mengonfirmasi Sol 6.2 high untuk implementasi terkoordinasi e0a017a dan Astra 6.3 medium untuk tes 3ef87c2. Kontrak berasal dari [spesifikasi 0011](../../specs/0011-antrean-dan-pengaturan-laju-video.md). Sesi IPv4 lokal memakai DTLS dan SRTP. [Penerima terisolasi](../../../scripts/video-test.sh) mengendalikan jam dan hasil percobaan UDP pertama tanpa mengubah transport produksi.

| AC | Bukti pada sesi dan peer |
| --- | --- |
| 1 | MTU 1 dan 40 ditolak. Dengan TWCC, nilai 0, 1200 dan 65535 menghasilkan paket 1202 byte. Pada MTU 60 penerima membuka 20, 26 dan 30 FU sesuai jumlah ekstensi, masing-masing membawa total 760 byte data setelah header NAL. |
| 2 | Sisa 19 slot menolak 20 paket tanpa memajukan RTP atau TWCC. Sisa 20 menerima semua. Batas serupa lulus untuk 26 dan 30 paket. Setelah pemadatan, nomor 70 tetap berpasangan dengan datagram lama dan frame baru mulai di 2098. |
| 3 | Target 4 Mbps memberi 875 byte/ms dan kapasitas 10500 byte. Pengisian dibatasi 50 ms. Hanya LAN bersih dapat melanjutkan frame saat kredit negatif. Setelah EAGAIN, ENOBUFS dan EINTR, dua percobaan per paket membawa byte yang sama. Peer membuka urutan 71–73 dengan TWCC 201–203, total sukses 96 byte. ENOBUFS menahan percobaan berikut sampai 2 ms. |
| 4 | Hambatan 150 ms mempertahankan dua paket. Pada 151 ms keduanya dilepas dan paket 73 terkirim. Saat kredit negatif, antrean tiga paket bertahan sampai 180 atau 250 ms dan dilepas satu ms kemudian. Permintaan tertunda muncul tepat di 300 ms. Dua penolakan frame 2049 paket menurunkan target sekali ke 3 Mbps. Kegagalan UDP permanen membuang satu paket dan video berikutnya berhasil. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (92/92), `scripts/video-test.sh --main10` (10/10, PT 110, Y=513) serta kompilasi dan eksekusi `scripts/transport_test.c` (5/5) keluar 0. Lint menyarankan peninjauan ukuran VideoFrame yang sudah ada. [Tes pacer](../../../pacer_tests.blood) memakai nilai RTT dan beban terkendali. Estimasi langsung mengikuti 0012.

Pada integrasi awal, tes ICE dan NACK sesekali gagal ketika video siap mengirim. Pemilik I/O kini memberi kesempatan menerima datagram hingga 1 ms jika pemanggil mengizinkan waktu tunggu. `poll(0)` tetap tanpa tunggu. Regresi di atas berjalan setelah perubahan itu.

Tiga pengulangan tanpa cache lulus masing-masing 92/92 tes Blood dan 9/9 uji penerima tanpa dekoder tambahan. `node scripts/browser-ipv4.mjs` keluar 0 pada Chromium 161.0.8219.4 dengan 30/30 skenario, termasuk dua gambar yang terdekode dan penghentian video saat izin berakhir.
