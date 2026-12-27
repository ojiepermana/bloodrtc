# Pengembangan dan verifikasi 0017

Pada main, dev17 (Sol 6.2 high) menulis [jalur DATA](../../../native/sctp.c) dan menghubungkan [konfirmasi DTLS](../../../session.blood) melalui [Rtc](../../../transport.blood) dalam tugas terkoordinasi. Pemimpin Astra 6.3 medium menulis tes dan menjalankan verifikasi. Metadata host Codex mengonfirmasi kedua model. Kontrak berasal dari [spesifikasi](../../specs/0017-pemulihan-dan-urutan-pesan.md). API antrean tetap sama. usrsctp membentuk asosiasi serta menangani kontrol dan reset.

## Bukti perilaku

Pada versi awal, pemeriksaan INIT gagal karena ruang yang diumumkan berbeda dari 262.144 byte. Setelah integrasi, pemimpin menguji sumber `71b2c53` dengan tes `ce15dd0`. [Dua asosiasi nyata](../../../scripts/sctp_test.c) bertukar paket lewat antarmuka native dengan jam buatan. [Dua sesi Blood](../../../scripts/video-test.sh) memakai UDP dan DTLS lokal, dengan satu fragmen sengaja dihilangkan di batas penulisan DTLS.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Satu fragmen tengah hilang dari 80 KiB. Satu pengiriman ulang cepat sebelum 200 ms memulihkan isi. Dua sesi menerima biner lalu teks end sekali. Penyiapan DATA dua kali sebelum penerimaan DTLS memberi paket identik. Batas awal 64 KiB, delapan pengulangan cepat dan 16 pengulangan T3 teramati. |
| AC-2 | Saat ruang nol, TSN penjajakan tetap sama pada 200, 400, 800 dan 1.000 ms. SACK membuka kembali jalur. Sebanyak 256 fragmen dengan pertukaran urutan menghasilkan 262.144 byte yang cocok. SACK mengumumkan nol lalu kapasitas penuh setelah pembacaan. |
| AC-3 | TSN relatif 2 lalu 1 pada input menghasilkan a dan b sebelum mouse 0. Duplikat tidak menghasilkan pesan lain. Urutan tetap benar saat TSN dan SSN berputar. |
| AC-4 | FORWARD-TSN melepas dua fragmen utuh dari aliran lain. Pasangan aliran tidak sah dan pengulangan kontrol tidak memajukan urutan. Rakitan yang kehilangan fragmen dibuang, termasuk ketika lompatan melampaui 128 slot. |
| AC-5 | Penarikan pengakuan selektif dua kali menyisakan ruang untuk tepat satu fragmen tambahan. SACK di luar rentang tidak membuka jendela. Kanal interaktif mendapat konfirmasi langsung, kanal biasa pada paket kedua atau 20 ms. |

## Regresi lokal

Semua perintah berikut keluar dengan kode 0. Log sementara ada di `/tmp/17reg4` dan `/tmp/17asanlog`.

* `blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus dengan 118 tes. Lint tetap menyarankan pengurangan ukuran VideoFrame.
* `cc -std=c11 -Wall -Wextra -Werror -I.rtc-deps/include scripts/sctp_test.c -L.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test && .blood/sctp_test` lulus 11 kasus. Pengulangan dengan `-fsanitize=address,undefined` juga lulus.
* `scripts/video-test.sh --main10` lulus 20 kasus dengan Y=513. `scripts/session-test.sh` lulus delapan kasus. Lima pemeriksaan transport C, pembanding SDP TailRTC dan `git diff --check` lulus.
* Pada `node scripts/browser-ipv4.mjs` dengan Chromium 161.0.8219.4, ID `19fc7485-5356-4bc6-974c-0fbf7d2b819f`, enam skenario pesan mengembalikan 6, 6, 7, 7, 32 dan 2 pesan. Kedua skenario kanal juga lulus. Log sementara ada di `/tmp/17all4`. Gangguan SCTP terkendali diuji pada pasangan native dan sesi Blood, bukan melalui jaringan publik.

Verifikasi AC-1 hingga AC-5 lulus. Kotak Kembangkan, tiga langkah dan Verifikasi dicentang. Ulasan independen dan tes masih diperlukan pada tahap ini.

## Perbaikan setelah ulasan

Regresi Chromium awal selesai dengan 38 skenario lulus. Ulasan pertama kemudian menemukan [BUG-001](bugs/BUG-001.md) pada AC-4. Tes tambahan membuktikan pesan berikutnya pada aliran yang sama hilang jika masih berada dalam batas kumulatif yang baru. Metadata Codex mengonfirmasi debug17 dan dev17b memakai Sol 6.2 high. Debugger mengubah urutan pemrosesan SSN. Developer baru memeriksa hasilnya dan mengulangi reproduksi dengan sukses. Uji native dengan sanitizer lulus kembali, termasuk kasus satu dan dua fragmen.

Pemimpin mengulangi perintah regresi di atas setelah perbaikan. Log `/tmp/17reg5` mencatat 118 tes Blood, 20 uji penerima, delapan uji sesi, 11 skenario SCTP, lima uji transport dan pembanding SDP lulus. Log sanitizer ada di `/tmp/17asan5`.
