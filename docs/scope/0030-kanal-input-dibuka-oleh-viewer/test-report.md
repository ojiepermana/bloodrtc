# Uji akhir 0030 pada macOS

**Lulus.** Semua kriteria [spesifikasi 0030](../../specs/0030-kanal-input-dibuka-oleh-viewer.md) terpenuhi. Dua sesi terpisah menghasilkan pilihan dan konfirmasi yang sama. Seluruh perintah di bawah dijalankan berurutan dari akar workspace pada macOS 27.3.1 (26C91), arm64, Blood 0.0.23, Apple clang 21.0.0, Node v26.15.1 dan Chromium 161.0.8219.4.

## Revisi

`git write-tree` sebelum dan sesudah pengujian menghasilkan `fc7aeb427fe8e442e9e4ceb6c4d0dd8c861e1c1e`, sama dengan [revisi yang diulas](review-report.md). `git merge-base HEAD aea741e` menghasilkan `aea741e357c058abdc9420176d8904193c09b43e`. Kedua pemeriksaan keluar dengan kode 0.

`git diff --cached --name-status aea741e` mencakup 26 berkas. Ada tiga berkas pada akar, empat di Host, lima di Viewer, lima di docs, tujuh di RTC dan dua skrip pengujian. `git diff --name-only` kosong. `git ls-files --others --exclude-standard` hanya mencatat laporan ulasan sebelum pembuatan laporan ini. Ketiga perintah keluar dengan kode 0.

## Hasil perintah

| Perintah | Exit | Harapan | Hasil |
| :--- | :---: | :--- | :--- |
| `git diff --cached --check` | 0 | Diff bersih | Tanpa diagnostik. |
| `blood check` | 0 | Workspace valid | `ok: check`. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | Seluruh tes workspace berjalan termasuk 10 tes 0030 | 159 dari 159 lulus, 0 gagal, 0 dilewati, 0 ditolak. |
| `tests/e2e/input-macos.sh` | 0 | Viewer menolak 256 sebelum tawaran dan dua sesi IPv4 berhasil | 256 ditolak tanpa berkas tawaran. `Host applied 17`, `Viewer confirmed 17`, `Host applied 42`, `Viewer confirmed 42`. |
| `scripts/receiver-test.sh` | 0 | Dua proses Blood terhubung dan bertukar media serta laporan | Satu Connected per sisi, satu SRTP PT 96 diterima dan satu SRTCP RR diterima pengirim. |
| `scripts/session-test.sh` | 0 | Sesi menutup dan melepas kedua port | 19 dari 19 lulus termasuk tiga tahap penutupan kanal. |
| `scripts/package-test.sh` | 0 | Paket RTC dan klien eksternal berfungsi | 156 dari 156 lulus, `PASS external client`. |
| `mkdir -p .blood` | 0 | Direktori keluaran tersedia | Direktori siap untuk biner SCTP. |
| `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/sctp_test.c -Lpackages/rtc/.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test` | 0 | Kompilasi SCTP tanpa peringatan | Biner berhasil dibuat. |
| `.blood/sctp_test` | 0 | Regresi SCTP lulus | 11 kelompok lulus termasuk fragmentasi, urutan, batas jendela dan pengiriman ulang. |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | Host lama menampilkan video, membalas input dan menolak kanal lain | 2 dari 2 lulus. Piksel AB, `pong:17`, kanal control ditolak tanpa balasan dan port bisa dipakai lagi pada kedua kasus. ID `12b51e0f-3e69-4c56-a710-3dcff047ae38`. |
| `node scripts/browser-ipv4.mjs` | 0 | Seluruh regresi Chromium pengirim lulus | 38 dari 38 lulus termasuk loopback, LAN, pencabutan dan kedaluwarsa izin. ID `f3a3608b-47ac-4cfe-ac67-0a1e0f2a0c66`. |

## Bukti per kriteria

* **AC-1.** Tes Receiver memeriksa permintaan setelah Connected, SCTP yang belum siap, paritas dan jumlah aliran. OPEN reliable ordered berlabel input masuk sekali. Hanya ACK lengkap berisi byte 2 pada PPID 50 dan SID yang sesuai sesudah OPEN menghasilkan satu ChannelOpened.
* **AC-2.** ACK dini termasuk yang tertahan oleh celah TSN, duplikat, OPEN peer dan data dari aliran lain diabaikan. Tes menolak pembukaan kedua dan kirim sebelum siap. Batas pesan 262144 byte diterima, 262145 ditolak. Antrean dibatasi 32 entri dan 524288 byte. Host menolak label lain dan kanal tambahan.
* **AC-3.** Reset aliran terkait dan akhir asosiasi membuang pesan. ACK lama diabaikan. Tes sesi berhasil memakai kembali kedua port setelah penutupan saat diminta, saat menunggu ACK dan saat pesan masih dalam antrean. Sesi berikutnya mengonfirmasi 42.
* **AC-4.** Dua program Blood hanya menukar SDP lewat direktori privat. Hanya Viewer menerima nomor dari skrip. Pilihan dan balasan melewati RTC pada loopback IPv4 tanpa perantara Python. Tes aplikasi menolak format salah dan balasan bernomor berbeda.
* **AC-5.** Regresi paket, klien, sesi, SCTP, Receiver, Host dan pengirim Chromium lulus.

Blood memperingatkan bahwa workspace memakai cache pengguna dan mengabaikan direktori lokal `.blood` sebagai penyimpanan workspace. Pesan `Host session failed` muncul pada kasus penolakan kanal control sesuai harapan. Semua pemeriksaan yang diminta berjalan dan lulus. Bukti Viewer terbatas pada kanal input aplikasi contoh di satu Mac. Perakitan H.264 pada Viewer menunggu scope 0031.
