# Hasil uji 0017 · Pemulihan dan urutan pesan

**AC-1 sampai AC-5 lulus.** Penguji independen `test17` menjalankan regresi pada `main` di `855c61e` terhadap `6d681c6`. Lingkungan lokal memakai macOS 27.3.1 arm64, Blood 0.0.23, Apple clang 21.0.0, Node.js 26.15.1 dan Chromium 161.0.8219.4.

## Hasil menurut [spesifikasi 0017](../../specs/0017-pemulihan-dan-urutan-pesan.md)

* **AC-1.** [Dua asosiasi SCTP](../../../scripts/sctp_test.c#L397) memulihkan fragmen kedua yang hilang dari 80 KiB dengan satu pengiriman ulang sebelum 200 ms. Isi cocok dan penanda `end` diterima sekali meski dikirim dua kali ke penerima. Pada [dua sesi Blood](../../../scripts/video-test.sh#L166), aplikasi menerima tepat dua pesan setelah kehilangan DATA, yaitu 81.920 byte biner lalu `end`. Batas pengiriman ulang cepat delapan fragmen dan batas T3 sebesar 16 fragmen lulus.
* **AC-2.** Saat jendela nol, [penjajakan](../../../scripts/sctp_test.c#L347) mempertahankan satu TSN pada interval 200, 400, 800 dan 1.000 ms. Sesudah SACK membuka jendela, penerima mendapat `b` lalu `c` tepat sekali per pesan. Pertukaran urutan pada 256 fragmen menghasilkan 262.144 byte yang cocok tanpa pengiriman ulang. Jendela terima turun ke nol, kembali menjadi 262.144 byte setelah pembacaan, lalu penanda tiba.
* **AC-3.** Pada [dua aliran](../../../scripts/sctp_test.c#L248), TSN relatif 2 lalu 1 pada `input` menghasilkan `a` lalu `b` sebelum TSN 0 pada `mouse`. Duplikat tidak menambah pesan. Urutan dan jumlah penyerahan juga tepat saat TSN dan SSN berputar.
* **AC-4.** [FORWARD-TSN](../../../scripts/sctp_test.c#L288) mempertahankan `ab` dari aliran lain dan membuang rakitan terputus. Pada uji ulang [BUG-001](bugs/BUG-001.md), setelah SSN 0 dilewati pada aliran yang sama, SSN 1 menghasilkan `b` atau `bc` sesuai jumlah fragmen. Pengulangan kontrol disusul SSN 2 menghasilkan hanya `d`.
* **AC-5.** [Penarikan SACK](../../../scripts/sctp_test.c#L375) yang diulang menghitung kembali 1.024 byte sekali. Jendela 3.072 byte menampung tepat satu fragmen baru. Kanal interaktif mendapat SACK segera. Aliran biasa mendapat SACK pada 20 ms atau saat paket kedua tiba.

## Eksekusi penguji

Dari akar paket, `bash /tmp/17run` termasuk `/tmp/17native` selesai dengan kode 0. Pemeriksaan rentang Git dan uji Chromium juga selesai dengan kode 0. Berikut perintah lengkap untuk mengulangnya dengan dependensi lokal yang sudah tersedia.

```sh
blood check
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test
cc -std=c11 -Wall -Wextra -Werror -I.rtc-deps/include scripts/sctp_test.c -L.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test
.blood/sctp_test
scripts/video-test.sh --main10
scripts/session-test.sh
cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test
.blood/transport_test
cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_sdp.c tailrtc/src/sdp*.c -o /tmp/17sdp
/tmp/17sdp
git diff --check
git diff --check 6d681c6..855c61e
node scripts/browser-ipv4.mjs --messages
```

Blood menjalankan 118 tes tanpa ada yang dilewati. Lint memberi saran ukuran salinan `VideoFrame` sebesar 72 byte. Seluruh 11 skenario SCTP (delapan untuk 0017), 20 tes penerima dengan Main 10 dan Y=513, delapan tes sesi, lima tes transport serta pembanding SDP TailRTC lulus.

Pada [uji pesan IPv4](../../../scripts/browser-ipv4.mjs) dengan ID `5d73d1cb-dfda-4600-83fd-76db46cbc5be`, enam kasus loopback mengembalikan 6, 6, 7, 7, 32 dan 2 pesan sesuai isi yang diharapkan. Uji kehilangan dan pengurutan ulang terkendali memakai pasangan lokal. Cakupan browser penguji terbatas pada Chromium di macOS.

## Bukti terpisah dari pemimpin

Log lokal pemimpin `/tmp/17all5` dari `node scripts/browser-ipv4.mjs` dengan ID `566c211b-008d-46fb-a4d2-ea2d5da72dde` memuat 38 hasil lulus pada Chromium 161.0.8219.4. Penguji memeriksa log dengan `rg -c '^PASS ' /tmp/17all5`. Keenam kasus pesan di atas juga tercakup dalam 38 hasil itu.

Perintah `shasum -c /tmp/17src5` mengonfirmasi kecocokan kelima berkas sumber dan tes dalam inventaris pemimpin. Perintah `git diff --name-status 383e35a..855c61e` hanya mencatat penambahan [laporan ulasan](review-report.md). Kedua pemeriksaan keluar dengan kode 0.
