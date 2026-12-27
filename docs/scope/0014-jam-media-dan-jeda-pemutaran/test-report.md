# 0014 · Hasil uji jam media dan jeda pemutaran

**AC-1 sampai AC-4 lulus.** Penguji independen `test14` menguji cabang `main` pada `f0b3d04bfa6cfd1abadfb9b6ea6bac2f09592f82` dengan basis `0f26ef7`. Pohon kerja bersih saat pengujian. Lingkungan lokal memakai Darwin 27.3.0 arm64, Blood 0.0.23, Apple clang 21.0.0 dan Node.js 26.15.1.

## Hasil menurut [spesifikasi 0014](../../specs/0014-jam-media-dan-jeda-pemutaran.md)

* **AC-1**. Penerima membaca waktu RTP video 91.530 dan audio 48.816 pada 1.017 ms dengan acuan satu detik. Dengan acuan 0 atau 999.999 ns, laporan pada 1 ms memberi 90 dan 48 tick. Penggantian acuan berhasil sebelum pengiriman pertama. Sebelum negosiasi dan setelah pengiriman, hasilnya `WrongState`.
* **AC-2**. Tanpa acuan, 100 ms setelah kiriman terakhir, laporan video menunjukkan 99.000 tick dan audio 52.800 tick. Saat kalender maju 10 detik dan jam monoton tetap, bagian detik NTP bertambah 10 dan kedua nilai RTP tetap. [Tes jam](../../../media_clock_tests.blood) juga memeriksa acuan di masa depan dan putaran nilai RTP 32 bit.
* **AC-3**. [Penerima](../../../scripts/video-test.sh) membuka paket video 22 byte dengan ID 5 dan minimum nol. Tanpa kesepakatan ekstensi, paket berukuran 14 byte dengan header RTP biasa. Pada RTT 10 ms, antrean 40 ms dan kehilangan 2 persen, maksimum mencapai 13 unit (130 ms). Tes terpisah memeriksa ambang RTT 3, 15 dan 20 ms, antrean 35 ms serta kehilangan 2 persen.
* **AC-4**. Pada RTT 16 ms, maksimum turun dari 35 ke 0 unit saat umur audio berubah dari 2.000 ke 2.001 ms. Setelah antrean dan kehilangan mereda, maksimum masih 10 pada 2.999 ms dan kembali ke 2 pada 3.001 ms. PLI, FIR dan NACK berisi empat nomor berbeda memperpanjang masa pemulihan. Pada [regresi BUG-001](bugs/BUG-001.md), ICE 12 ms menggantikan RR 60 ms. Pembaruan ICE dalam milidetik yang sama memperpanjang persetujuan selama 30 detik dan mempertahankan RTT 12 ms. Batas turun dari 14 ke 2 setelah lebih dari tiga detik.

## Eksekusi dan batas pengujian

`bash /tmp/14run` selesai dengan kode 0. Log `/tmp/14testrun.log` mencatat perintah berikut.

```sh
blood check
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test
scripts/video-test.sh --main10
cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test
.blood/transport_test
cc -std=gnu11 -Itailrtc/include -Itailrtc/src -I.rtc-deps/include tailrtc/tests/test_sdp.c tailrtc/src/sdp*.c -o /tmp/14sdp
/tmp/14sdp
git diff --check
shasum -a 256 -c /tmp/14fixedsha
```

Pemeriksaan Blood lulus. Lint memberi saran `large_copy_struct` karena ukuran `VideoFrame` 72 byte melampaui ambang 64 byte. Seluruh 113 tes Blood dan 16 tes penerima lulus, termasuk empat tes jam dan dua tes penerima untuk 0014. Main 10 PT 110 menghasilkan gambar 128×96 dengan Y=513. Kelima tes transport C lulus dan pembanding SDP menghasilkan `test_sdp: PASS`. Pemeriksaan tambahan `git diff --check 0f26ef7..HEAD` lulus.

Astra menjalankan `node scripts/browser-ipv4.mjs`. Penguji memeriksa log `/tmp/14fixedbrowser` untuk run ID c071fc4c-666e-4263-aa67-9b22ef1f8085 Chromium 161.0.8219.4 dan mencocokkan SHA-256 seluruh 36 berkas sumber dan skrip. Chromium lulus 30 dari 30 skenario, mencakup 13 wire, 9 loopback, 7 LAN dan 1 delayed-consent. Pada `wire/bundle` dan `wire/activeBundle`, Chromium menerima 50 paket audio per sesi, membaca laporan audio dan video, serta mendekode dua gambar dengan `pixels=AB`. Aplikasi menerima satu input per sesi.

Pengujian memakai jam terkendali untuk memeriksa waktu laporan dan isi ekstensi. Waktu tampil aktual di layar dan selisih antara keluaran pengeras suara dan gambar berada di luar pengukuran ini.
