# 0015 · Hasil uji pembukaan dan pemilihan kanal

**AC-1 sampai AC-4 lulus.** Penguji independen `test15` menjalankan rangkaian yang sudah ditinjau pada `main`, revisi `43169b4dd2c1d04d17e2cac259d57126f2320e79` terhadap `d3e4841`. Lingkungan lokal memakai macOS 27.3.1 arm64, Blood 0.0.23, Apple clang 21.0.0, Node.js 26.15.1, Playwright 1.66.1 dan Chromium 161.0.8219.4.

## Hasil menurut [spesifikasi 0015](../../specs/0015-pembukaan-dan-pemilihan-kanal.md)

* **AC-1**. [Penerima](../../../scripts/video-test.sh) membuang INIT_ACK dan COOKIE_ACK pertama. Kedua peran DTLS berhasil membentuk asosiasi SCTP sebelum kanal balasan tersedia. Port bawaan 5.000 dan port 65.535 diterima. Port nol dan 65.536 ditolak. [Tes native](../../../scripts/sctp_test.c) mengamati pengulangan INIT setelah 200, 400, 800 dan 1.000 ms.
* **AC-2**. Port, CRC, tag dan panjang yang salah gagal membentuk asosiasi. Cookie sesi lain dan cookie berumur 60.001 ms ditolak. Cookie berumur 60.000 ms diterima. [Tes OPEN](../../../transport_tests.blood) menolak arah, jenis, parameter, panjang dan UTF-8 yang salah. Label sah 145 byte muncul utuh sekali meski OPEN diulang. Saat penerima uji menahan ACK, kiriman menghasilkan `NotReady`. Setelah antrean tersedia, aplikasi menerima satu label awal, `control`.
* **AC-3**. Pada kedua peran, Chromium membuka `mouse`, `control`, `input`, `chat` dan `again`. Aplikasi menerima `move` dari `mouse`. Upaya membalas saat hanya `mouse` terbuka dan setelah reset `input` menghasilkan `NotReady`. Dari enam pesan masuk, empat balasan tiba berurutan di `control`, `input`, `input` dan `again`. Kanal terakhir memakai ulang ID setelah reset. Kedua sesi mendekode gambar A dan B. Saat Blood membuka `input` dahulu, kanal itu tetap terpilih setelah `mouse` dan `Input` dibuka.
* **AC-4**. ABORT dan SHUTDOWN dengan tag salah mempertahankan kesiapan data. Dengan tag sah, kedua status data menjadi `false` dan kiriman baru menghasilkan `NotReady`. Koneksi dan DTLS tetap aktif. Penerima mengautentikasi paket SRTP, memperoleh paket RTP 14 byte dan memeriksa dua byte H.264 sesudah tiap penutupan.

## Eksekusi dan bukti

`bash /tmp/15run` dan `node /tmp/15focused.mjs` masing-masing selesai dengan kode 0. Log lokal tersaring ada di `/tmp/15tester.log` dan `/tmp/15testerbrowser.log`. Rangkaian pertama menjalankan perintah berikut dari akar paket.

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
cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_sdp.c tailrtc/src/sdp*.c -o /tmp/15sdp
/tmp/15sdp
git diff --check
```

Seluruh 116 tes Blood, 18 tes penerima dan 8 tes sesi lulus. Jumlah gagal dan dilewati nol. Main 10 menghasilkan gambar 128×96 dengan Y=513. Tes SCTP, lima pemeriksaan transport C dan pembanding SDP lulus. Lint memberi saran lama tentang ukuran `VideoFrame` 72 byte. `git diff --check d3e4841..HEAD` juga selesai dengan kode 0.

Saya membandingkan skrip sementara dengan [skrip Chromium](../../../scripts/browser-ipv4.mjs). Hanya pemanggilan 30 skenario lain yang dihapus. Uji mandiri `channels` dan `activeChannels` lulus 2/2 pada loopback IPv4, ID `73555c7f-d739-4a7b-b700-23d6fb08982a`. Untuk regresi browser lengkap, saya memeriksa log pemimpin `/tmp/15browser2` dari `node scripts/browser-ipv4.mjs`, ID `df89deef-3998-40b5-ad53-9f2f81b97feb`. Seluruh 32 skenario lulus, mencakup 11 loopback, 7 LAN, 13 wire dan 1 delayed-consent. `shasum -a 256 -c /tmp/15sha` mencocokkan 34 berkas dengan kode yang diuji, kode keluar 0.
