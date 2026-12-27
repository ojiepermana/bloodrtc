# Hasil uji 0016 · Pesan teks dan biner

**AC-1 sampai AC-4 lulus.** Penguji independen `test16` menjalankan pengujian pada `main`, revisi `801f95a` terhadap `5596918`. Lingkungan lokal memakai macOS 27.3.1 arm64, Blood 0.0.23, Apple clang 21.0.0, Node.js 26.15.1 dan Chromium 161.0.8219.4.

## Bukti menurut [spesifikasi 0016](../../specs/0016-pesan-teks-dan-biner.md)

* **AC-1.** [Chromium](../../../scripts/browser-ipv4.mjs) membedakan teks `é`, biner `00 ff 00`, string kosong dan ArrayBuffer kosong. [Aplikasi](../../../probe.blood) membandingkan setiap balasan dengan isi awal. Dalam [uji dua sesi](../../../transport_tests.blood), `poll_with` menerima empat pesan berurutan dengan panjang 3, 0, 0 dan 2 byte. UTF-8 cacat dan dua bentuk pengisi kosong yang salah dibuang sebelum pesan sah berikutnya.
* **AC-2.** Tanpa atribut SDP atau dengan nilai 1.024, 0 dan 300.000, Chromium menerima tepat 65.536, 1.024, 262.144 dan 262.144 byte. Tambahan satu byte menghasilkan `TooLarge` pada tiap kasus. Jawaban mengumumkan batas masuk 262.144 byte. Penerima membuang rakitan 262.145 byte tanpa panggilan balik. [Uji SDP](../../../session_tests.blood) menerima nilai maksimum u64 dan menolak tanda, eksponen serta luapan.
* **AC-3.** [Uji SCTP](../../../scripts/sctp_test.c) mencatat 80 fragmen masing-masing 1.024 byte dengan TSN berurutan dan satu SSN, lalu penanda `end`. Chromium mengembalikan seluruh pola 81.920 byte sesuai urutan meski aplikasi telah mengubah buffer. Perubahan PPID di tengah rakitan menyebabkan pesan dibuang. Dengan satu slot tersisa, SCTP menolak 1.025 byte dan masih menerima 1.024 byte.
* **AC-4.** Sebelum kanal siap, pesan tepat pada batas menghasilkan `NotReady`, sedangkan satu byte lebih menghasilkan `TooLarge`. Sesudah penutupan, hasilnya `Closed`. Tanpa memanggil `poll` di antara kiriman, aplikasi memenuhi 32 slot pesan dengan pesan kosong. Pada percobaan kedua, dua pesan 256 KiB memenuhi kapasitas byte. Kiriman satu byte berikutnya menghasilkan `QueueFull` pada kedua percobaan. Chromium mengembalikan tepat 32 dan 2 pesan dengan isi semula.

### Uji ulang [BUG-001](bugs/BUG-001.md)

[Penyedia uji](../../../scripts/video-test.sh#L160) menolak sementara biner 1.025 byte dan mengizinkan penanda pendek. Selama tiga panggilan `poll`, kedua entri tetap utuh pada posisi semula dan penerima belum mendapat pesan. Sesudah tekanan dilepas, penerima mendapat biner lalu `end` masing-masing sekali. Antrean pengirim kosong. Temuan cakupan AC-3 lulus uji ulang.

## Eksekusi dan regresi

Saya menjalankan `bash /tmp/16run` dari akar paket, termasuk bagian SCTP dari `/tmp/16native`, lalu memeriksa rentang Git dan menjalankan Chromium secara terpisah. Semua perintah berikut selesai dengan kode 0. Log lokal tersedia di `/tmp/16tester.log` dan `/tmp/16testerbrowser.log`.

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
cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_sdp.c tailrtc/src/sdp*.c -o /tmp/16sdp
/tmp/16sdp
git diff --check
git diff --check 5596918..HEAD
node scripts/browser-ipv4.mjs --messages
```

Blood lulus 118/118, penerima 19/19 dan sesi 8/8, tanpa tes dilewati. Main 10 menghasilkan gambar 128×96 dengan Y=513. SCTP, lima pemeriksaan transport C dan pembanding SDP lulus. Lint memberi saran lama tentang ukuran `VideoFrame` 72 byte.

Uji mandiri Chromium pada loopback IPv4 lulus 6/6, ID `6d1ac707-8512-4c9e-89f1-77e0755c89d5`. Skenario `absent`, `small`, `unlimited`, `capped`, `descriptors` dan `bytes` mengembalikan 6, 6, 7, 7, 32 dan 2 pesan. Keenam sesi mendekode gambar A dan B.

Untuk regresi penuh, saya memeriksa log pemimpin `/tmp/16all` dari `node scripts/browser-ipv4.mjs` pada `eaaef35`, ID `e988fb93-8d39-45cf-bf6b-20a9968f5830`. Ada 38 skenario unik yang lulus, terdiri dari 17 loopback, 7 LAN, 13 wire dan 1 delayed-consent. Enam skenario pesan termasuk di dalamnya. Perintah `git diff --exit-code eaaef35..HEAD -- '*.blood' native scripts/browser-ipv4.mjs` selesai dengan kode 0. Perubahan sesudah regresi itu hanya menyentuh dokumentasi dan skrip penerima yang diuji ulang di atas.
