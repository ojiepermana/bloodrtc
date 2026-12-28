# Verifikasi sesi desktop 0033

Basis `aec4fdd` pada main, macOS 27.3.1 arm64, Blood 0.0.23 dan CMake native 4.5.1. Astra memimpin dan menyusun [spesifikasi](../../specs/0033-sesi-desktop-macos-tanpa-python.md). Subagen Architect Astra memeriksa rancangan. Sol menulis aplikasi, tes dan panduan aplikasi melalui tugas implementasi terkoordinasi. Metadata Codex mengonfirmasi model dan tingkat penalaran. Pengguna meminta satu commit sesudah seluruh gate dan Graphify.

## Bukti aplikasi

* AC-1. `tests/e2e/desktop-clean-macos.sh` memakai salinan sumber, HOME dan cache paket baru serta PATH yang mengecualikan Python. Tujuh dependensi Blood dan checksum tiga arsip native terverifikasi. Kedua program arm64 memiliki titik masuk main. nm dan otool menunjukkan ScreenCaptureKit dan encoder VideoToolbox di Host serta dekoder VideoToolbox dan Metal di Viewer. Pustaka dinamis langsung berasal dari sistem. Saat video aktif, ps melihat dua proses saudara tanpa anak. Pemeriksaan ini berupa sampel. Hanya offer, request dan answer terlihat dalam direktori sesi. Pemeriksaan kode menelusuri video dan input melalui RTC. Alat regresi browser lama berjalan terpisah.
* AC-2 dan AC-3. `tests/e2e/desktop-macos.sh` memeriksa dua posisi penanda 00 dari render Metal pada sesi baru. Klik otomatis menggunakan antrean peristiwa jendela. Pilihan 17 dan 42 cocok dengan tanda terima dan digit 120 × 80. Penundaan 400 ms membuktikan bahwa gambar 00 sesudah klik belum meluluskan sesi. Gambar salah dan balasan salah masing-masing menghasilkan kegagalan Viewer tanpa keluaran sukses.
* AC-4. Penutupan jendela aktif menghentikan Host setelah tiga frame. Simulasi SCStreamErrorUserDeclined di callback pencarian menghentikannya pada nol frame. Tidak ada perubahan izin macOS. Kedua kasus berakhir dengan kegagalan Viewer pada tenggat. Enam sesi Developer mencatat pelepasan tangkapan dan 12 bind ulang sesudah proses keluar.

## Regresi pada sumber akhir

Semua perintah berikut keluar 0. `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus 177/177. Dalam tests/e2e, input-macos.sh lulus dua sesi dan viewer-macos.sh lulus sembilan skenario. Dalam scripts, receiver-test.sh menerima SRTP PT 96 dan SRTCP RR, session-test.sh lulus 19/19, video-test.sh 27/27 dan opsi --main10 28/28 dengan Y 513. package-test.sh lulus 169/169 dan klien eksternal.

Chromium 161.0.8219.4 lulus dua skenario `node scripts/browser-ipv4.mjs --host --release` (02f2294d-e81d-4920-8ae7-628a89f7c6a9) dan 38 skenario `node scripts/browser-ipv4.mjs` (9ba17e6c-258b-48c6-be2a-6c25f2d49e75). Paket RTC dan skrip pengirim tidak berubah.

## Pengulangan build bersih

Dalam satu uji bersamaan dengan Chromium, bind terakhir sesudah simulasi penolakan gagal dengan Address already in use (keluar 1). Kedua proses sudah keluar. Pemilik port saat itu tidak diketahui. Pengujian ulang mempertahankan pemeriksaan yang sama.

Pengulangan Leader setelah Chromium selesai menjalankan sesi jaringan lulus (keluar 0). Build bersih lulus 177/177 dan enam sesi, termasuk tiga gambar 00 setelah klik 42. Semua 12 bind ulang berhasil, termasuk 52856 dan 49939 setelah simulasi penolakan.

## Perbaikan setelah ulasan pertama

Subagen Developer Sol kedua memperbaiki pelaporan galat penghentian. Host memisahkan pemberitahuan berhenti dari delegat ScreenCaptureKit dan kegagalan tahap enkode. Jika callback penghentian memberi galat atau tidak tiba dalam satu detik, pembersihan tetap berjalan dan Host gagal. Pada simulasi stop-error, Viewer memverifikasi 42 dan keluar 0. Host mencetak Capture release failed, keluar 1 dan tidak mencetak Capture released atau Host applied.

Tes CoreMedia memakai fungsi produksi langsung untuk memeriksa byte SPS, PPS dan IDR, penghilangan SEI, batas 65.536 serta 65.537 byte, panjang nol, data kurang, header terpotong serta IDR hilang atau ganda. Uji desktop kini mencakup tujuh sesi dan 14 bind ulang.

Semua perintah regresi di atas diulang dan keluar 0 dengan jumlah yang sama. Chromium mencatat 4ff7adca-40b1-4733-810e-8c12c052adc0 (Host) dan 77981b7f-c198-4c6b-801d-61bf6da5993a (pengirim).

Build bersih pada sumber hasil perbaikan juga keluar 0. Tujuh sesi lulus dengan 14 bind ulang, termasuk 58744 dan 57642 untuk stop-error. Penutupan jendela kali ini terjadi sesudah dua frame.
