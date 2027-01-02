# 0002 · Implementasi dan verifikasi sesi IPv4

Pada 26 Desember 2026, pemeriksaan runtime lulus untuk kelima kriteria di `0073e30` pada `main`. Hasil ini mencakup macOS arm64 27.3.1, Blood 0.0.23, Node.js 26.15.1 dan Chromium 161.0.8219.4 melalui Playwright 1.66.1. Kedua ujung memakai komputer yang sama. Skenario LAN memeriksa alamat IPv4 antarmuka jaringan dan port yang dipilih di statistik browser. Uji ini tidak mengukur jalur fisik antarperangkat.

## Pelaksanaan

Rancangan yang sudah dicentang diadopsi dari `42f447a`. Pemilik proyek memilih OpenSSL 3, libSRTP2 dan usrsctp lewat FFI tipis. Metadata Codex mengonfirmasi subagent Developer `dev01` memakai GPT-6.3 Astra dengan penalaran tinggi. Ia mengerjakan implementasi terkoordinasi dengan panduan logika `develop`. Koordinator Astra menyatukan penyiapan lokal, tes API dan pengamatan paket. Verifikasi langsung memakai mode `check verify`. Jalur spec dipertahankan sesuai pilihan pemilik proyek.

| Commit | Cakupan dan pemilik |
| --- | --- |
| `ff61670` | Koordinator menyiapkan dependensi dan preferensi tes. |
| `ac649bb` | Developer menerapkan sesi Blood, jawaban SDP, ICE, video, kanal dan pengikat native. |
| `0073e30` | Developer membuat program uji dan skenario Chromium. Koordinator menambahkan pengamatan UDP, tes Blood dan petunjuk penggunaan. |

Selama pengerjaan, aktivitas lain menggabungkan graf dan petunjuk proyek dari `11d537f` melalui `c69237a`. Keduanya di luar scope 0002. Perbandingan dengan `11d537f` mencakup seluruh perubahan fitur. Salinan TailRTC tetap utuh.

## Bukti runtime

Jalankan [langkah penyiapan](../../panduan-rtc.md#menjalankan-sesi-ipv4) lalu `node scripts/browser-ipv4.mjs`. Proses keluar dengan kode 0 untuk 12 skenario dalam percobaan `f3f3756e-8a4b-4251-8db1-8a89b877c4bd`. Sepuluh skenario langsung mengulang lima kondisi di loopback dan LAN. Dua skenario loopback tambahan memakai perantara UDP lokal.

| AC | Harapan dan pemeriksaan | Pengamatan |
| --- | --- | --- |
| AC-1 | Cocokkan port dari soket dengan SDP dan pasangan kandidat di Chromium. | Video PT 96, H.264 mode 1, `rtcp-mux`. Jika ditawarkan, aplikasi berbagi port dan grup BUNDLE yang sama. |
| AC-2 | Coba kirim sebelum izin dan saat kanal belum dibuka. Tahan tiga balasan STUN, lalu ulangi dengan sidik keliru. | `NotReady` di Bound, Checking dan Securing, juga untuk teks sebelum OPEN. Nol paket media atau data aplikasi dini. Setelah izin ada 12 paket media. Sidik salah memicu `IdentityMismatch` tanpa Connected, video, pembukaan kanal atau pesan. |
| AC-3 | Kirim gambar merah dan biru pada waktu RTP 90000 dan 93000 dengan atau tanpa kanal. | Canvas menangkap urutan AB dan browser melaporkan dua frame terdekode. Kedua peran DTLS berhasil. |
| AC-4 | Browser membuka `input`, mengirim `ping:17` dan menunggu balasan. | Satu OPEN, satu notifikasi pesan dan satu balasan utuh `pong:17`. |
| AC-5 | Tutup dua kali, tutup dari callback, dan uji kegagalan identitas. | Callback menerima Deferred. Pengikatan ulang port berhasil pada semua skenario saat proses pengirim masih hidup. |

## Pemeriksaan lokal

Semua perintah di bawah keluar dengan kode 0. Arsip sumber diperiksa dengan SHA-256. Build terpisah memakai OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0. Blood memerlukan jalur native di luar direktori cadangan `.blood/`, sehingga pustaka ada di `.rtc-deps/`.

| Perintah | Hasil |
| --- | --- |
| `./scripts/prepare-rtc.sh` dan `./scripts/prepare-rtc.sh --browser` | Pustaka statis tertaut, FFmpeg 9.0 dan Chromium tersedia di lingkungan lokal. |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Dua pengikat C lolos. |
| `blood check` dan `blood lint` | Pemeriksaan tipe lulus, nol temuan lint. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 11 tes sesi dan 3 regresi lulus tanpa cache. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | Seluruh 14 tes lulus tanpa cache. |
| `blood build --release -o .blood/rtc-demo` dan `blood build streamlyrtc.probe.main --release -o .blood/rtc-probe-release` | Kedua biner berhasil dibangun. Demo tetap menghasilkan 20 byte dan 100 ms. |

Pemanggil menjalankan `poll` atau `poll_with` secara berkala. Browser memulai ICE, sesi mempertahankan satu sumber terverifikasi, dan encoder menyertakan SPS/PPS pada keyframe. Pengujian selanjutnya untuk perluasan ICE, audio, kompatibilitas dan pemulihan media tetap berada dalam scope masing-masing.

## Perbaikan setelah ulasan pertama

Subagent Developer `dev02` memakai GPT-6.3 Astra dengan penalaran tinggi. Ia mengerjakan dua temuan baru dari `127a178`. [BUG-001](bugs/BUG-001.md) memuat reproduksi dan perbaikan perakitan pesan di `e20f49d`. [BUG-002](bugs/BUG-002.md) mencatat celah cakupan izin aktif. Regresi untuk keduanya ada di `fad9936`.

Koordinator mengulangi semua pemeriksaan lokal di atas dengan dependensi yang sama. Kedua pengujian Blood menjalankan 17 tes masing-masing, seluruhnya lulus tanpa cache. Pemeriksaan C, `blood check`, `blood lint`, kedua build rilis, demo, dan `node --check scripts/browser-ipv4.mjs` keluar dengan kode 0.

`node scripts/browser-ipv4.mjs` lulus dalam 16 skenario pada percobaan `6f41d749-a263-4c27-886e-2e4f83f39f1f`. Dua ukuran teks, 245.760 dan 262.144 byte, menghasilkan masing-masing satu input utuh dan pesan pendek sesudahnya, dengan dua balasan berurutan. Pada jalur aktif, penolakan 403 yang sah dan lima pembaruan tanpa jawaban menghasilkan tepat satu peristiwa putus per kasus, masing-masing `ConsentRevoked` dan `ConsentExpired`. Pengamatan UDP mencatat nol kiriman aplikasi dini atau terlambat. Keempat skenario tambahan juga berhasil mengikat ulang port.
