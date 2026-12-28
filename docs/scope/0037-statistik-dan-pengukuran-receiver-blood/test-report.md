# Tes akhir 0037 pada macOS arm64

Penguji gpt-6.2-sol medium menjalankan rangkaian pada sumber yang disetujui peninjau. Sidik jari workflow `f3ac8ebd87707f3286c130709ecb80f2f5b61ad9af767438df0471f5b2cb8b98`. Basis Git `7ac40ea` dengan perubahan lokal. Mesin Mac16,11, macOS 27.3.1, Blood 0.0.23.

## Regresi pengirim dan penerima

Keempat belas langkah menghasilkan exit 0 pada putaran akhir. Tidak ada pengulangan kasus 403 yang diperlukan. [Verifikasi pengembangan](development-report.md) mencatat kegagalan awal.

| Perintah | Hasil |
|---|---|
| `blood check` | Lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 209 dari 209 |
| `tests/e2e/input-macos.sh` | Dua pilihan dan video H.264 |
| `tests/e2e/viewer-macos.sh` | VideoToolbox, Metal, PLI, input dan buka ulang |
| `tests/e2e/desktop-macos.sh` | Gambar baru setelah dekoder ditahan, kegagalan dan pemakaian ulang port |
| `scripts/receiver-test.sh` | Dua proses Blood, SRTP dan RR melalui SRTCP |
| `scripts/session-test.sh` | 22 dari 22 |
| `scripts/video-test.sh` | 28 dari 28 |
| `scripts/video-test.sh --main10` | 29 dari 29 |
| `scripts/package-test.sh` | 200 dari 200 dan konsumen eksternal |
| `node scripts/browser-ipv4.mjs --host --release` | 2 dari 2, run eaaf1fc1-4210-43e8-ae6f-c8e835dc1cec |
| `node scripts/browser-ipv4.mjs` | 38 dari 38, run f479fe2a-8ad7-4071-9716-e8272b3734a6 |
| `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/transport_test.c -Lpackages/rtc/.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o "$T/transport_test"` | Kompilasi berhasil di direktori sementara |
| `"$T/transport_test"` | 5 kelompok lulus |

## Pengukuran satu sesi

Di tests/e2e/measure, `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus 12 tes. Dari akar, jalankan `tests/e2e/measure-macos.sh <kasus>` untuk setiap baris. Metode sck-metal-window-v1, seed 1, beban desktop-120x80-loopback diikuti nama kasus. Urutan gambar adalah tangkapan, pengajuan, penerimaan, lengkap, pengambilan, dekode dan sinkronisasi GPU.

| Kasus | Exit | Gambar | Diganti | RTT (ms) | Jendela (ms) |
|---|---:|---|---:|---:|---:|
| normal | 0 | 9 / 9 / 4 / 4 / 4 / 4 / 4 | 0 | 0,854 | 108,139 |
| normal ulang | 0 | 9 / 9 / 4 / 4 / 4 / 4 / 4 | 0 | 1,360 | 112,389 |
| hold | 0 | 9 / 9 / 7 / 7 / 4 / 4 / 4 | 3 | 0,997 | 741,260 |
| late-picture | 0 | 10 / 10 / 7 / 7 / 7 / 7 / 7 | 0 | 0,539 | 502,472 |

Pada sesi pertama tangkapan 4 cocok dengan RTP 117000. Waktu dari callback tangkapan hingga hasil dekode tersedia adalah 23,511 ms dan hingga sinkronisasi GPU 27,024 ms. Lima pengajuan berikutnya terjadi setelah Viewer tutup. Pada hold, lima gambar tanpa pasangan terdiri dari tiga penggantian dan dua pengajuan setelah tutup.

Enam kegagalan terkontrol menghasilkan exit 1 sesuai harapan. Pada wrong-ack tidak ada RTT sah. Pada wrong-picture, RTT 1,453 ms tanpa hasil visual, 21 dari 24 paket terkirim. Pada stop-error, Host gagal tetapi RTT 1,285 ms dan waktu visual 80,636 ms tersedia. Close dan deny melaporkan kegagalan kedua sisi. Disconnect menyimpan satu gambar dan tiga paket tanpa dekode atau sinkronisasi GPU.

`compare` menerima dua sesi normal dan menolak pasangan normal dengan hold. Empat penggabungan berkas kosong atau hilang mempertahankan sisi valid. Tiga belas perubahan pada metadata, status, waktu dan penghitung ditolak. Sepuluh JSON diperiksa tanpa SDP, gambar, isi input atau log mentah. Angka ini berasal dari satu Mac dan perubahan piksel jendela. Pengamatan tidak membuktikan waktu panel fisik.

## Pemeriksaan tambahan setelah penutupan dokumentasi

Sesudah gate akhir lulus, satu pengulangan workspace mencatat 208/209. Tes 0029 untuk pemeriksaan balik saat nominasi mengembalikan DisconnectReason tag 2. Uji tunggal dengan engine native lulus 1/1 dan pengulangan lengkap tanpa perubahan kode lulus 209/209. Penyebab kegagalan sementara ini dan kasus 403 pada verifikasi awal belum dipastikan.
