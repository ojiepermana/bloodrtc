# Tes akhir 0038 pada macOS arm64

## Putaran pertama

**FAIL pada AC-2.** Dua dari tiga sesi utama mencapai 840 penanda unik berurutan. Pada sesi ketiga, sumber memerlukan 14,000174 detik untuk 839 interval, melampaui batas 14 detik sebesar 0,174 ms. Tangkapan dan GPU kehilangan nomor 302. Pengamat jendela kehilangan 294 dan 302. Sesi kontrol lulus. Kegagalan ini menahan penerimaan 0038.

Penguji Sol menjalankan `tests/e2e/bench-macos.sh` dari akar repo sebelum regresi. Exit 1. Empat baris JSONL tersimpan di `/tmp/rtc38-check.042snN/final.json`, stderr di `/tmp/rtc38-check.042snN/final.log`. Basis `4102e0249082929487d2d0f730ea828de85778cd+dirty`, sidik jari workflow `cd2ce07763293dcd6340b2ea32696d3939146045af1a133923e73130cc119d38`. Mesin Mac16,11 arm64, macOS 27.3.1, Blood 0.0.23. Metode sck-h264-metal-60-v1, beban 1920x1080-60-loopback, seed 1. Pengukuran hanya berlaku untuk loopback IPv4 pada Mac ini.

## Bukti per sesi

Penanda unik dihitung pada pemanasan 1–180, bagian stabil 181–1020 dan ekor 1021–1080. Rentang stabil memakai waktu penanda 181 hingga 1020. Semua tahap mencatat nol sampel tidak valid, termasuk salah urut. Pengamatan berulang tidak menambah jumlah unik. Sesi 276701966 mematikan pengamat jendela Viewer.

| Sesi | Tahap | Pemanasan | Stabil | Ekor | Total unik | Ulang | Rentang stabil (s) | Hilang di bagian stabil |
|---|---|---:|---:|---:|---:|---:|---:|---|
| 180290692 | Sumber | 180 | 840 | 60 | 1080 | 0 | 13,983931 | — |
| 180290692 | Tangkapan | 168 | 840 | 60 | 1068 | 0 | 13,984159 | — |
| 180290692 | GPU | 168 | 840 | 60 | 1068 | 0 | 13,983648 | — |
| 180290692 | Jendela | 168 | 840 | 60 | 1068 | 11 | 13,984035 | — |
| 510516136 | Sumber | 180 | 840 | 60 | 1080 | 0 | 13,984257 | — |
| 510516136 | Tangkapan | 167 | 840 | 60 | 1067 | 0 | 13,982914 | — |
| 510516136 | GPU | 167 | 840 | 60 | 1067 | 0 | 13,982801 | — |
| 510516136 | Jendela | 166 | 840 | 60 | 1066 | 11 | 13,984823 | — |
| 3379641770 | Sumber | 180 | 840 | 60 | 1080 | 0 | 14,000174 | — |
| 3379641770 | Tangkapan | 166 | 839 | 60 | 1065 | 0 | 14,016975 | 302 |
| 3379641770 | GPU | 166 | 839 | 60 | 1065 | 0 | 14,034122 | 302 |
| 3379641770 | Jendela | 166 | 838 | 60 | 1064 | 8 | 14,031624 | 294, 302 |
| 276701966 | Sumber | 180 | 840 | 60 | 1080 | 0 | 13,983173 | — |
| 276701966 | Tangkapan | 173 | 840 | 60 | 1073 | 0 | 13,984951 | — |
| 276701966 | GPU | 173 | 840 | 60 | 1073 | 0 | 13,983746 | — |

Semua sesi memenuhi pemeriksaan ukuran 1920 × 1080. Host dan Viewer masing-masing keluar dengan kode 0 dalam keempat sesi. Skrip mendeteksi dua proses aplikasi tanpa proses anak pada waktu pengambilan sampel. `otool -L` menunjukkan dependensi sistem untuk ketiga biner. Pengecekan berkas signaling serta pengikatan ulang kedua port UDP lulus di tiap sesi.

## Latensi

Setiap sel berisi median / P95 dalam ms dengan peringkat dibulatkan ke atas. Empat kolom video memakai 840 sampel stabil per sesi yang lulus. Sesi 3379641770 memakai 839 pasangan tangkapan ke GPU dan 839 durasi perintah Metal, serta 838 pasangan untuk kedua jalur ke jendela. Setiap sesi memiliki 18 pilihan berurutan, 18 penerapan dengan balasan cocok dan 18 perubahan visual. Respons visual diukur hingga perubahan piksel jendela atau hingga callback GPU pada kontrol. Callback memberi batas atas waktu penyelesaian. Waktu panel fisik tidak diukur.

| Sesi | Tangkapan ke GPU | Tangkapan ke jendela | Sumber ke jendela | Perintah Metal | RTT | Respons visual |
|---|---:|---:|---:|---:|---:|---:|
| 180290692 | 96,867 / 101,259 | 116,253 / 117,400 | 136,748 / 138,157 | 0,146 / 3,704 | 0,259 / 5,036 | 145,654 / 147,748 |
| 510516136 | 96,720 / 101,879 | 116,219 / 117,983 | 136,855 / 139,229 | 0,150 / 5,146 | 0,278 / 3,762 | 144,983 / 195,215 |
| 3379641770 | 112,789 / 117,572 | 132,728 / 134,756 | 170,495 / 173,399 | 0,147 / 4,032 | 0,293 / 6,732 | 184,397 / 188,944 |
| 276701966 | 96,212 / 101,208 | — | — | 0,227 / 4,523 | 1,441 / 6,996 | 127,225 / 134,842 |

## Biaya sesi

CPU dalam persen satu inti memakai waktu user dan sistem dibagi masa hidup proses. GPU sistem mencakup beban latar dan dilaporkan sebagai median / P95 dalam persen, dengan lima sampel sebelum tiap sesi. Bitrate memakai byte video aktual termasuk RTX dikali delapan dibagi masa hidup Host.

| Sesi | CPU Host / Viewer (%) | Host / Viewer (s) | GPU sebelum (%) | GPU aktif (%) | Sampel aktif | Byte video | Mbps |
|---|---:|---:|---:|---:|---:|---:|---:|
| 180290692 | 10,54 / 7,22 | 19,55 / 19,12 | 24 / 27 | 46 / 51 | 35 | 19589270 | 8,016 |
| 510516136 | 12,48 / 8,07 | 19,15 / 18,72 | 27 / 33 | 47 / 52 | 34 | 19570047 | 8,175 |
| 3379641770 | 12,56 / 8,36 | 19,19 / 18,77 | 28 / 33 | 48 / 53 | 34 | 19528683 | 8,141 |
| 276701966 | 19,12 / 10,44 | 19,30 / 18,87 | 31 / 37 | 49 / 54 | 34 | 19678667 | 8,157 |

## Regresi macOS 0037

Dari akar repo, `T=/tmp/rtc38-check.042snN/tests`. Perintah `sh "$T/suite.sh"` keluar 1 pada sesi normal pertama di 0037. Sesi 3419418698 melaporkan `sender counters or unsent packets`. Host mengajukan 9 gambar dengan total 27 paket dan mengirim 24 paket. Lima pengajuan terakhir terjadi sesudah Viewer tutup. Keduanya melaporkan ok, RTT 1,441 ms dan respons visual 138,478 ms. Bukti awal disimpan sebagai `$T/normal-first.json`. Penyebab belum dipastikan.

| Perintah | Exit | Hasil |
|---|---:|---|
| `blood check` | 0 | Lulus |
| `env BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 212/212 |
| `(cd tests/e2e/bench && blood check && BLOOD_NO_VERDICT_CACHE=1 blood test)` | 0 | 3/3 termasuk hilang, salah urut, balasan tanpa gambar dan kegagalan tutup |
| `tests/e2e/input-macos.sh` | 0 | 17 dan 42 serta H.264 |
| `tests/e2e/viewer-macos.sh` | 0 | VideoToolbox, Metal, input, buka ulang dan kasus negatif |
| `tests/e2e/desktop-macos.sh` | 0 | Konversi AVCC, dekoder ditahan, piksel baru, kegagalan dan ikat ulang port |
| `scripts/session-test.sh` | 0 | 22/22 |
| `scripts/video-test.sh` | 0 | 28/28 |
| `scripts/video-test.sh --main10` | 0 | 29/29 |
| `scripts/package-test.sh` | 0 | 201/201 dan konsumen eksternal |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | 2/2, db5ad77d-94c4-4341-9735-0986c0442af1 |
| `node scripts/browser-ipv4.mjs` | 0 | 38/38 termasuk LAN, d6c8140b-2b3c-45a5-9f85-a9dae7461699 |
| `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/transport_test.c -Lpackages/rtc/.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o "$T/transport_test"` | 0 | Kompilasi berhasil |
| `"$T/transport_test"` | 0 | 5 kelompok lulus |
| `scripts/receiver-test.sh` | 0 | Dijalankan terpisah, dua proses Blood dan laporan balik SRTCP |

### Pengukuran 0037

`sh "$T/proof.sh"` mengulang bagian pengukuran hingga selesai dengan exit 0. `(cd tests/e2e/measure && blood check && BLOOD_NO_VERDICT_CACHE=1 blood test)` lulus pada kedua putaran, exit 0 dan 12/12. Tabel memakai `tests/e2e/measure-macos.sh <kasus>` dengan nama kasus persis di kolom pertama. Enam kasus negatif memberi exit 1 sesuai harapan.

| Kasus | Exit | Tangkapan / antre / terima / lengkap / ambil / ganti / dekode / GPU | RTT (ms) | Jendela (ms) |
|---|---:|---|---:|---:|
| normal (awal) | 1 | 9 / 9 / 4 / 4 / 4 / 0 / 4 / 4 | 1,441 | 138,478 |
| normal | 0 | 9 / 9 / 4 / 4 / 4 / 0 / 4 / 4 | 0,996 | 97,234 |
| normal (kedua) | 0 | 9 / 9 / 4 / 4 / 4 / 0 / 4 / 4 | 0,946 | 91,047 |
| hold | 0 | 9 / 8 / 7 / 7 / 4 / 3 / 4 / 4 | 1,123 | 754,405 |
| late-picture | 0 | 10 / 10 / 7 / 7 / 7 / 0 / 7 / 7 | 0,343 | 517,621 |
| wrong-ack | 1 | 9 / 9 / 3 / 3 / 3 / 0 / 3 / 3 | — | — |
| wrong-picture | 1 | 9 / 9 / 4 / 4 / 4 / 0 / 4 / 4 | 0,945 | — |
| stop-error | 1 | 9 / 9 / 4 / 4 / 4 / 0 / 4 / 4 | 0,816 | 165,304 |
| close | 1 | 3 / 3 / 3 / 3 / 3 / 0 / 3 / 3 | — | — |
| deny | 1 | 0 / 0 / 0 / 0 / 0 / 0 / 0 / 0 | — | — |
| disconnect | 1 | 1 / 1 / 1 / 1 / 1 / 0 / 0 / 0 | — | — |

`tests/e2e/measure-macos.sh compare "$T/normal.json" "$T/normal2.json"` keluar 0. `tests/e2e/measure-macos.sh compare "$T/normal.json" "$T/hold.json"` keluar 1 sesuai harapan. `(cd tests/e2e/measure && blood build -o "$T/report")` dan `node "$T/partial.cjs"` masing-masing keluar 0. Kedua penggabungan dengan satu berkas kosong menghasilkan exit 1 dan mempertahankan sisi yang valid. Ketiga belas perbandingan yang dimodifikasi ditolak dengan exit 1.


## Pengulangan AC-2 pada 28 Desember 2026

**FAIL pada pengulangan.** Dua dari tiga sesi utama lulus. Seluruh tahap aktif mencatat 840 nomor stabil berurutan. Pada sesi utama 1749625361, rentang stabil melampaui 14 detik di sumber, tangkapan, GPU dan jendela. Pada kontrol 3050654391, tangkapan melewati batas sebesar 6,176 ms. Keempat sesi lulus pemeriksaan isolasi proses dan pengikatan ulang port. AC-2 tetap menahan penerimaan.

Penguji menjalankan `tests/e2e/bench-macos.sh` sekali dari akar repo pada sidik jari workflow yang sama. Exit 1. Bukti ada di `/tmp/rtc38-check.042snN/repeat.json` dan `/tmp/rtc38-check.042snN/repeat.log`. Kedua putaran mencatat revisi `4102e0249082929487d2d0f730ea828de85778cd+dirty`, mesin `Mac16,11-arm64-27.3.1`, metode `sck-h264-metal-60-v1`, beban `1920x1080-60-loopback` dan seed 1.

### Penanda per sesi

| Sesi | Tahap | Pemanasan | Stabil | Ekor | Total unik | Ulang | Tidak valid | Rentang stabil (s) | Hilang di bagian stabil |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2103936274 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,983782 | — |
| 2103936274 | Tangkapan | 170 | 840 | 60 | 1070 | 0 | 0 | 13,982860 | — |
| 2103936274 | GPU | 170 | 840 | 60 | 1070 | 0 | 0 | 13,984375 | — |
| 2103936274 | Jendela | 170 | 840 | 60 | 1070 | 8 | 0 | 13,983276 | — |
| 3335982285 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,984249 | — |
| 3335982285 | Tangkapan | 165 | 840 | 60 | 1065 | 0 | 0 | 13,979322 | — |
| 3335982285 | GPU | 165 | 840 | 60 | 1065 | 0 | 0 | 13,983782 | — |
| 3335982285 | Jendela | 165 | 840 | 60 | 1065 | 11 | 0 | 13,982881 | — |
| 1749625361 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 14,032933 | — |
| 1749625361 | Tangkapan | 166 | 840 | 60 | 1066 | 0 | 0 | 14,051404 | — |
| 1749625361 | GPU | 166 | 840 | 60 | 1066 | 0 | 0 | 14,084272 | — |
| 1749625361 | Jendela | 166 | 840 | 60 | 1066 | 13 | 0 | 14,085760 | — |
| 3050654391 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,983353 | — |
| 3050654391 | Tangkapan | 169 | 840 | 60 | 1069 | 0 | 0 | 14,006176 | — |
| 3050654391 | GPU | 169 | 840 | 60 | 1069 | 0 | 0 | 13,999236 | — |

### Latensi pengulangan

Median / P95 dalam ms. Jumlah sampel mengikuti urutan enam kolom latensi. Kontrol memakai callback GPU untuk respons visual.

| Sesi | Tangkapan ke GPU | Tangkapan ke jendela | Sumber ke jendela | Perintah Metal | RTT | Respons visual | Sampel |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2103936274 | 95,240 / 98,105 | 115,873 / 119,426 | 138,244 / 141,261 | 0,208 / 1,737 | 0,526 / 3,585 | 152,162 / 169,255 | 840 / 840 / 840 / 840 / 18 / 18 |
| 3335982285 | 95,341 / 97,946 | 115,977 / 118,488 | 138,086 / 140,303 | 0,201 / 1,548 | 0,416 / 3,865 | 145,408 / 195,744 | 840 / 840 / 840 / 840 / 18 / 18 |
| 1749625361 | 129,335 / 133,884 | 149,149 / 150,525 | 186,466 / 201,844 | 0,114 / 3,181 | 0,290 / 25,566 | 178,591 / 210,813 | 840 / 840 / 840 / 840 / 18 / 18 |
| 3050654391 | 96,578 / 99,995 | — | — | 0,125 / 2,326 | 0,342 / 3,234 | 148,209 / 150,489 | 840 / 0 / 0 / 840 / 18 / 18 |

### Biaya dan penghentian pengulangan

Satuan dan perhitungan mengikuti putaran pertama. GPU sebelum dan selama sesi memakai median / P95.

| Sesi | CPU Host / Viewer (%) | Host / Viewer (s) | GPU sebelum (%) | GPU aktif (%) | Sampel sebelum / aktif | Byte video | Mbps | Exit Host / Viewer |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2103936274 | 17,38 / 11,11 | 19,33 / 18,91 | 26 / 30 | 50 / 53 | 5 / 34 | 19623107 | 8,121 | 0 / 0 |
| 3335982285 | 16,40 / 10,52 | 19,15 / 18,72 | 23 / 42 | 50 / 52 | 5 / 34 | 19529764 | 8,159 | 0 / 0 |
| 1749625361 | 10,66 / 7,26 | 19,23 / 18,86 | 40 / 49 | 48 / 53 | 5 / 35 | 19549218 | 8,133 | 0 / 0 |
| 3050654391 | 14,70 / 8,48 | 19,18 / 18,76 | 41 / 45 | 51 / 57 | 5 / 34 | 19607187 | 8,178 | 0 / 0 |

## Tes akhir setelah perbaikan waktu BUG-001

**PASS untuk pengukuran 0038 pada satu Mac.** Pada 28 Desember 2026 penguji menjalankan `tests/e2e/bench-macos.sh` sekali dari akar repo sebelum regresi, exit 0. Tiga sesi utama memperlihatkan 840 nomor berurutan di jendela Viewer dan kontrol menyelesaikan 840 gambar pada GPU. Keempat sesi mencatat 18 pilihan dengan balasan dan perubahan visual yang cocok. Semua daftar kegagalan kosong.

Sidik jari workflow `dfd90f18126b6ee124827f3f071d6f59e3932fca95ac2a2f5bfba61e58c3e4ab`, basis `4102e0249082929487d2d0f730ea828de85778cd+dirty`, mesin `Mac16,11-arm64-27.3.1`, metode `sck-h264-metal-60-v1`, beban `1920x1080-60-loopback`, seed 1. Bukti lokal di `T=/tmp/rtc38-check.042snN/after`, dengan empat baris JSONL di `$T/final.json` dan stderr di `$T/final.log`.

### Penanda dan waktu

Tidak ada nomor hilang atau salah urut pada bagian stabil 181–1020 di seluruh tahap aktif. Kontrol 578349348 mematikan pengamat jendela. Rentang tangkapan kontrol hanya 0,356 ms di bawah batas 14 detik. Putaran sebelumnya gagal pada sesi 3379641770, 1749625361 dan 3050654391. Hasil ini berlaku untuk beban saat pengujian di Mac tersebut.

| Sesi | Tahap | Pemanasan | Stabil | Ekor | Total unik | Ulang | Tidak valid | Rentang stabil (s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3544422516 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,982826 |
| 3544422516 | Tangkapan | 175 | 840 | 60 | 1075 | 0 | 0 | 13,985680 |
| 3544422516 | GPU | 175 | 840 | 60 | 1075 | 0 | 0 | 13,983867 |
| 3544422516 | Jendela | 175 | 840 | 60 | 1075 | 8 | 0 | 13,983317 |
| 2815410956 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,983541 |
| 2815410956 | Tangkapan | 167 | 840 | 60 | 1067 | 0 | 0 | 13,983926 |
| 2815410956 | GPU | 167 | 840 | 60 | 1067 | 0 | 0 | 13,983140 |
| 2815410956 | Jendela | 167 | 840 | 60 | 1067 | 9 | 0 | 13,983247 |
| 1083624208 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,983466 |
| 1083624208 | Tangkapan | 167 | 840 | 60 | 1067 | 0 | 0 | 13,983612 |
| 1083624208 | GPU | 167 | 840 | 60 | 1067 | 0 | 0 | 13,983401 |
| 1083624208 | Jendela | 167 | 840 | 60 | 1067 | 11 | 0 | 13,983131 |
| 578349348 | Sumber | 180 | 840 | 60 | 1080 | 0 | 0 | 13,981883 |
| 578349348 | Tangkapan | 169 | 840 | 60 | 1069 | 0 | 0 | 13,999644 |
| 578349348 | GPU | 169 | 840 | 60 | 1069 | 0 | 0 | 13,998901 |

### Latensi setelah perbaikan

Median / P95 dalam ms. Setiap jalur video aktif memakai 840 pasangan stabil. RTT dan respons visual memakai 18 sampel per sesi. Penguji mengamati perubahan di jendela pada sesi utama dan memakai callback GPU pada kontrol.

| Sesi | Tangkapan ke GPU | Tangkapan ke jendela | Sumber ke jendela | Perintah Metal | RTT | Respons visual |
| --- | --- | --- | --- | --- | --- | --- |
| 3544422516 | 95,639 / 100,022 | 116,105 / 120,288 | 137,936 / 141,896 | 0,204 / 3,810 | 0,400 / 8,359 | 150,353 / 156,639 |
| 2815410956 | 96,775 / 100,307 | 116,272 / 117,620 | 136,895 / 138,553 | 0,132 / 2,914 | 0,313 / 6,404 | 147,527 / 150,520 |
| 1083624208 | 96,508 / 99,897 | 116,224 / 117,487 | 137,112 / 138,454 | 0,145 / 2,915 | 0,278 / 3,090 | 143,687 / 194,397 |
| 578349348 | 97,244 / 100,630 | — | — | 0,146 / 3,000 | 0,260 / 6,532 | 131,267 / 148,614 |

### Biaya dan penutupan setelah perbaikan

GPU sistem mencakup beban latar, dengan median / P95 sebelum dan selama sesi. Semua sesi lulus pemeriksaan ukuran 1920 × 1080, isolasi proses, berkas signaling dan pengikatan ulang kedua port UDP. Pemeriksaan dependensi sistem Host, Viewer dan alat laporan juga lulus.

| Sesi | CPU Host / Viewer (%) | Host / Viewer (s) | GPU sebelum (%) | GPU aktif (%) | Sampel sebelum / aktif | Byte video | Mbps | Exit Host / Viewer |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3544422516 | 17,77 / 11,37 | 19,41 / 18,99 | 34 / 43 | 50 / 53 | 5 / 34 | 19715175 | 8,126 | 0 / 0 |
| 2815410956 | 11,85 / 8,01 | 19,15 / 18,72 | 35 / 44 | 47 / 53 | 5 / 34 | 19562820 | 8,172 | 0 / 0 |
| 1083624208 | 11,79 / 8,28 | 19,26 / 18,83 | 37 / 47 | 47 / 55 | 5 / 34 | 19566171 | 8,127 | 0 / 0 |
| 578349348 | 11,25 / 6,50 | 19,20 / 18,78 | 27 / 34 | 48 / 53 | 5 / 34 | 19602195 | 8,168 | 0 / 0 |

### Regresi akhir macOS

Penguji menjalankan `sh "$T/suite.sh"` dari akar repo. `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus di akar (212/212), `tests/e2e/bench` (3/3) dan `tests/e2e/measure` (12/12).

| Perintah | Exit | Bukti |
| --- | --- | --- |
| `tests/e2e/input-macos.sh` | 0 | Pilihan 17 dan 42, IDR dan P |
| `tests/e2e/viewer-macos.sh` | 0 | VideoToolbox, Metal, input, buka ulang dan kasus negatif |
| `tests/e2e/desktop-macos.sh` | 0 | Piksel baru setelah dekoder ditahan, kasus negatif dan pemakaian ulang port |
| `scripts/session-test.sh` | 0 | 22/22 |
| `scripts/video-test.sh` dan `scripts/video-test.sh --main10` | 0 / 0 | 28/28 dan 29/29 |
| `scripts/package-test.sh` | 0 | 201/201 dan konsumen eksternal |
| `node scripts/browser-ipv4.mjs --host --release` | 0 | 2/2, run 9a6c7e6c-1d40-4721-86c7-a710b4f0b4b9 |
| `node scripts/browser-ipv4.mjs` | 0 | 38/38, run 2dbc915a-0165-4c50-8ec0-c0e397a24edf |
| Kompilasi C11 dengan `-Wall -Wextra -Werror` dan `"$T/transport_test"` | 0 / 0 | Lima kelompok lulus |
| `scripts/receiver-test.sh` | 0 | Dua proses Blood, satu paket SRTP dan satu laporan RR melalui SRTCP |

Pada 0037, kedua sesi normal 1293943605 dan 1789633152, `hold` dan `late-picture` keluar 0. Sesi normal kedua mengantrekan tujuh dari delapan tangkapan. Kegagalan penghitung pengirim pada 3419418698 di putaran awal tidak muncul kembali dan penyebabnya masih terbuka. Kasus `wrong-ack`, `wrong-picture`, `stop-error`, `close`, `deny` dan `disconnect` masing-masing keluar 1 sesuai harapan. Perbandingan normal dengan normal keluar 0 dan normal dengan hold keluar 1.

Build alat laporan 0037 dan `node "$T/partial.cjs"` keluar 0. Dua penggabungan dengan satu berkas kosong mempertahankan sisi yang valid dan 13 perbandingan yang diubah ditolak.

**Putusan akhir penguji 0038 pada macOS arm64: PASS.** Skrip regresi lengkap keluar 0 pada percobaan pertama setelah perbaikan. Bukti mencakup loopback IPv4 di Mac ini. Waktu panel fisik, perbandingan LAN dan kesetaraan dengan acuan lama berada di luar pengukuran ini.
