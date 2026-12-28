# Uji akhir 0029 di macOS

**AC-1 sampai AC-5 lulus.** Tester independen menjalankan rangkaian uji secara berurutan pada macOS 27.3.1 arm64 dengan Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4.

`git write-tree` sebelum dan sesudah tes menghasilkan `0fdba292dbcfbedbd9a501b10936850d74fa4ca8`, sama dengan [ulasan independen](review-report.md). Inventaris `git diff --cached --name-status da6338e` mencakup 19 berkas terhadap `da6338e894eaed818331886979d933ed860b4b8b`. Tidak ada perubahan di luar indeks pada berkas terlacak. Sebelum pengujian hanya laporan ulasan yang belum terlacak.

## Eksekusi

| Perintah | Harapan | Hasil teramati | Exit |
|---|---|---|---|
| `git diff --cached --check` | Diff bersih | Lulus sebelum dan sesudah tes | 0 |
| `blood check` | Workspace valid | `ok: check` | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | Semua tes workspace berjalan | 149 dari 149 lulus, termasuk tujuh tes 0029 | 0 |
| `scripts/receiver-test.sh` | Dua proses terhubung dan bertukar paket | Satu Connected per sisi, satu SRTP PT 96 diterima dan satu RR SRTCP kembali ke pengirim | 0 |
| `scripts/session-test.sh` | Sesi berakhir sekali dan port bebas | 18 dari 18 lulus, termasuk tiga kasus 0029 | 0 |
| `scripts/package-test.sh` | Paket dapat dipakai mandiri | 149 dari 149 lulus dan klien eksternal lulus | 0 |
| `mkdir -p .blood` | Direktori uji tersedia | Siap untuk kompilasi | 0 |
| `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/transport_test.c -Lpackages/rtc/.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi sesuai README | Biner terbentuk tanpa peringatan | 0 |
| `.blood/transport_test` | Penyedia native lulus uji paket, pemasangan kunci dan pemulihan DTLS | Lima kelompok lulus, termasuk kegagalan konteks kedua dan ketiga pada kedua peran | 0 |
| `node scripts/browser-ipv4.mjs --host --release` | Host menjawab input dan menolak kanal lain | 2 dari 2 lulus. Piksel AB, pong:17, kanal salah tanpa balasan dan port bebas pada kedua kasus | 0 |
| `node scripts/browser-ipv4.mjs` | Regresi peramban pengirim lulus | 38 dari 38 lulus, meliputi 17 loopback, 13 wire, 7 LAN dan 1 delayed consent | 0 |

## Bukti penerimaan dan batas

* AC-1 dan AC-2. Dua proses Blood berjalan pada loopback IPv4. Tes transport memeriksa peran ICE, transaksi nominasi dan alamat peer sebelum DTLS. Tes sesi menolak sidik yang keliru dengan satu IdentityMismatch.
* AC-3. Tes memeriksa paket dini, sumber asing, PT dan SSRC keliru, kerusakan, padding dan replay. Pemrosesan RTCP mempertahankan penolakan duplikat dan paket video baru diterima.
* AC-4. Tes memeriksa pembaruan izin, ConsentExpired, pencabutan dengan 403 dan pengikatan ulang port pada empat fase. Uji 32 detik dengan penghentian poll pengirim tercatat di [verifikasi pengembangan](development-report.md). Uji akhir memakai tes tenggat Receiver dalam suite.
* AC-5. Pengirim lama lulus regresi paket, Host dan Chromium. ID eksekusi Host `e28473b3-98a5-4558-8fc5-72abfc8673c0` dan pengirim `b2bde2b4-7a66-49a9-aca5-fe350aadaf20`. Pesan `Host session failed` sesuai kasus negatif `wrongChannel` yang mensyaratkan proses anak keluar 1, tanpa balasan dan port bebas.

Nol tes gagal atau dilewati pada rangkaian akhir. Kegagalan sesaat 0015 AC-3 saat pengembangan tidak terulang pada eksekusi berurutan ini. Penyebabnya masih belum diketahui. Blood memberi peringatan bahwa workspace memakai cache pengguna. Uji Receiver membuktikan transport lokal pada satu Mac. Skenario LAN menguji pengirim lama. Kanal input Receiver dan perakitan frame H.264 mengikuti scope 0030 dan 0031.
