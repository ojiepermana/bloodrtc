# Bukti browser desktop pada macOS

Penerimaan 0025 hanya mencakup pengirim dan penerima macOS 27.3.1 arm64 pada satu Mac M4 Pro. Linux dan Windows ditunda. L1, L2, L3, W1, W2 dan W3 tetap `NotRun`. [Scope](../0025-interoperabilitas-browser-desktop.md) dan [spesifikasi](../../specs/0025-interoperabilitas-browser-desktop.md) tetap berjalan. Kotak lintas sistem tetap kosong.

## Cara mengulang

Gunakan Blood 0.0.23 d1b78d0b, Node 26.15.1, OpenSSL 3.5.10, libSRTP 2.8.3 serta alat dari `sh scripts/prepare-rtc.sh` dan `sh scripts/prepare-rtc.sh --browser`. Dari akar paket jalankan perintah berikut satu per satu. Tekan **Start RTC test** di Firefox dan Safari. Chrome membuka halaman dan menekan tombol lewat Playwright. Halaman memutar nada pelan. Jangan mengubah volume perangkat.

```sh
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test
blood build --release streamlyrtc.desktop.main -o .blood/desktop
node --test scripts/desktop-evidence.test.mjs
node scripts/desktop-browser.mjs M1
node scripts/desktop-browser.mjs M2
node scripts/desktop-browser.mjs M3
```

Firefox memakai aplikasi di /Applications secara bawaan. `FIREFOX_APP` bisa menunjuk Firefox.app resmi lain. `STREAMLY_FIREFOX_PROFILE` opsional menunjuk direktori khusus uji yang sudah dibuat dan dapat digunakan kembali. Jangan gunakan profil pribadi. Tanpa variabel itu, alat membuat dan membersihkan profil sementara. Firefox memakai antarmuka en dengan IPv4 lokal karena kanal tidak terbuka dalam 8 detik pada loopback. Signaling tetap melalui HTTP loopback dengan alamat acak satu kali. Output JSON per sesi memisahkan tawaran, jawaban dan pengamatan tanpa menyimpan SDP.

## AC-1 dan AC-3

| Sel dan browser | Jalur IPv4 | Profil H.264 dan PT | HEVC pada tawaran asli | Opus PT | Stereo ditawarkan | Batas pesan peer |
| --- | --- | --- | --- | --- | --- | --- |
| M1 Google Chrome for Testing 161.0.8219.4 | loopback | 64001f, 118 | Main 49 dan Main10 51 | 111 | tidak | 262144 |
| M2 Firefox 162.0.2 | LAN satu host | 42e01f, 126 | tidak ada | 109 | ya | 1073741823 |
| M3 Safari 27.3.1 | loopback | 640c1f, 96 | 35 tanpa profile-id | 111 | tidak | 262144 |

Tawaran video recvonly dijawab sendonly. Opus mengikuti arah yang sama di tahap 1 dan 3, dengan jawaban stereo dan batas pesan lokal 262144. Tahap 2 menolak bagian audio. TWCC, transport-cc dan playout-delay ditawarkan dan dijawab. Pengamatan ini hanya membuktikan negosiasi ekstensi. Nada mono tidak menguji pemisahan stereo. H.264 memakai sumber Baseline. M1 mendekode sumber HEVC 8 bit dan 10 bit secara terpisah. M2 tidak menawarkan kedua profil dan memutar H.264 sebagai cadangan. M3 memutar sumber Main 8 bit melalui H.265 tanpa profil eksplisit untuk kedua preferensi. Tidak ada bukti dekode Main10 di M3. Kasus terakhir tiap sel membatasi penerima ke H.264 saat pengirim mengutamakan Main10.

## AC-2, AC-4 dan AC-5

Setiap baris mewakili satu koneksi. Tanggal UTC 27 Desember 2026. Kolom PT memuat video dan RTX yang dipilih. Tiap pasangan angka dekode membandingkan dua sampel framesDecoded pada laporan masuk yang sama. Kolom paket menunjukkan total paket video lalu audio pada akhir tiap tahap. Waktu tutup dalam milidetik mengukur bind ulang pengirim lalu penutupan browser. Semua sesi selesai tanpa intervensi setelah mulai.

| Sel | Preferensi | Run ID | PT | Dekode | Paket | Tutup |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | H.264 | 10cef8d2-c99f-4db1-92c6-7679b6bea403 | 118/119 | 4→5, 7→8, 10→11 | 20/23, 32/23, 44/38 | 5/33 |
| M1 | Main | 6aeba15a-9209-4391-b642-9a36e0e894c7 | 49/50 | 4→5, 10→11, 16→17 | 24/28, 48/28, 72/57 | 3/33 |
| M1 | Main10 | 46b1ea37-347a-407b-bef9-bc66aaf738bc | 51/52 | 4→5, 10→11, 16→17 | 24/28, 48/28, 72/57 | 4/33 |
| M1 | Main10, H.264 saja | 0a2fcfe9-01eb-48d3-841e-060eb91d0c90 | 118 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/38 | 3/33 |
| M2 | H.264 | 9d616032-8c42-43dd-aa45-75a6170a469b | 126/127 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/36 | 3/31 |
| M2 | Main | 6613f203-22a5-4fa8-81a0-911d11c4dc73 | 126/127 | 4→5, 2→3, 5→6 | 20/23, 32/23, 44/39 | 2/30 |
| M2 | Main10 | 02926e83-a889-4971-adae-a8fdedfd8b0a | 126/127 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/37 | 3/31 |
| M2 | Main10, H.264 saja | c33a6942-c223-4683-b01c-6db94c8a5b06 | 126 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/37 | 2/31 |
| M3 | H.264 | 46b9ce9f-0e1e-4719-bd0c-03107647c622 | 96/97 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/36 | 6/34 |
| M3 | Main | 159a40ce-291d-4a8f-9d00-8f25ca655175 | 35/36 | 4→5, 10→11, 16→17 | 28/32, 52/32, 76/62 | 3/35 |
| M3 | Main10 | a3c2bdaa-c1cb-4e30-8b40-f3438efde497 | 35/36 | 4→5, 10→11, 16→17 | 28/32, 52/32, 76/62 | 3/32 |
| M3 | Main10, H.264 saja | 9822c18e-c6b8-49bf-a7a3-12a00e5ba709 | 96 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/37 | 3/33 |

Semua sesi memperlihatkan pasangan nomor 1 dan 2, 3 dan 4, lalu 5 dan 6 melalui penanda biner pada gambar sintetis. Web Audio mengukur puncak 1008 Hz untuk nada acuan 1 kHz, hening lalu 1008 Hz kembali. Penerima audio pertama dihentikan dan penerima baru ditambahkan pada koneksi yang sama. Setiap tahap memerlukan satu `ping-<run_id>-<tahap>`, balasan pong yang cocok, biner 00 ff 00, teks kosong dan biner kosong. Probe memeriksa urutan empat masukan. Browser memeriksa jenis dan isi balasan. Kanal dan koneksi berstatus closed, pengirim mengembalikan Complete dan port dapat diikat ulang selama proses masih hidup.

Batas pengamatan 8 detik per pemeriksaan media, kanal atau pengumpulan kandidat, 5 detik per sisi untuk tutup, 60 detik per sesi pengirim dan 120 detik per browser. Pengujian negatif menolak versi hilang, bukti connected saja, penghitung macet, gambar lama, nada yang tidak kembali, pesan kurang dan penutupan sepihak.

Semua perintah pemeriksaan, kompilasi dan pengujian di atas keluar 0. Blood menjalankan 139 dari 139 pengujian, Node menjalankan 6 dari 6. Empat simulasi Node untuk [izin pemutaran](bugs/BUG-005.md) menghasilkan playback Blocked tanpa pesan galat mentah. Uji ulang mencakup [kecocokan PT dan sumber](bugs/BUG-003.md) serta [kegagalan sebelum tawaran atau saat pipa berakhir](bugs/BUG-004.md). [Pemulihan audio](bugs/BUG-001.md) dan [penghitung dekode](bugs/BUG-002.md) mencatat kegagalan awal dan cara mengulang. Astra menulis sumber dan pengujian. Subagent Developer Sol memeriksa jalur dan mereproduksi kegagalan. Dua debugger Sol menyelidiki salinan sementara atau fixture di memori.
