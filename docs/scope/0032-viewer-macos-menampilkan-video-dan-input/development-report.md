# Verifikasi Viewer 0032

Basis `3306131` pada main, macOS 27.3.1 arm64 dan Blood 0.0.23. Astra memimpin dan menulis [spesifikasi](../../specs/0032-viewer-macos-menampilkan-video-dan-input.md) setelah pemeriksaan arsitektur Astra dan pemeriksaan silang Sol. Subagen Sol mengimplementasikan aplikasi dan tes sebagai tugas terkoordinasi. Debugger Sol memperbaiki [BUG-001](bugs/BUG-001.md). Identitas subagen diperiksa melalui metadata host Codex. Pengguna meminta satu commit setelah semua gate dan Graphify.

## Hasil verifikasi langsung

* AC-1 dan AC-2. `tests/e2e/viewer-macos.sh` membuka jendela Blood UI dan mengirim peristiwa penunjuk ke tombol. Host menerapkan 17 dan 42. Viewer mencocokkan 96 sel area video dan balasan tiap sesi. Hanya offer, request dan answer dalam direktori sesi. Gambar salah dan balasan salah masing-masing ditolak.
* AC-3. Dalam satu proses, dua jendela berurutan memulai dengan 00 biru pada 96 × 64 dan berakhir dengan digit putih di atas hijau pada 120 × 80. Tiap IDR membawa konfigurasi sendiri. Pembacaan Metal menguji render ulang pengajuan jendela. Saat jendela ditutup dengan hasil pekerjaan kedua yang belum diambil UI, Viewer keluar gagal tanpa melaporkan keberhasilan palsu.
* AC-4. Selama tampilan ditahan 750 ms, tugas jaringan menerima balasan 42 yang ditunda Host selama 400 ms. IDR rusak menghasilkan kegagalan dekode setelah penerimaan balasan. Gambar hilang mencapai tenggat 10 detik. Setelah perbaikan diagnostik, pengulangan oleh debugger, developer dan leader lulus.
* AC-5. `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus 174/174. `tests/e2e/input-macos.sh` mempertahankan kedua pilihan dan byte IDR serta P. Skrip di scripts/ lulus untuk receiver-test.sh (SRTP dan RR), session-test.sh (19), video-test.sh (27), video-test.sh --main10 (28, Y 513), package-test.sh (169 dan klien eksternal).
* Chromium 161.0.8219.4. `node scripts/browser-ipv4.mjs --host --release` lulus 2/2 termasuk penolakan kanal control (f9c6af50-8736-477d-beb1-1287f52ab17e). `node scripts/browser-ipv4.mjs` lulus 38/38 (0feb0d85-936a-4d57-a835-ed7355427153). Semua perintah verifikasi akhir keluar 0.

Ruang lingkup terbatas pada gambar acuan dan koneksi lokal di macOS. Klik berasal dari antrean peristiwa jendela. Waktu tampilan panel fisik tidak diukur.

## Verifikasi setelah ulasan pertama

Sol memisahkan validasi Annex B dari FFI serta mempertahankan polling saat penayangan gambar balasan gagal. Pada kasus invalid-late, Viewer mencatat `Decode failed`, `Receipt verified 17`, lalu `Viewer session failed`. Kode keluar 1 tanpa keluaran sukses. Uji penutupan membuktikan UI belum mengambil hasil. Uji ini tidak mengukur apakah pekerja VideoToolbox masih aktif ketika UI melepas referensi.

Semua perintah di atas diulang. Tes workspace tanpa cache lulus 176/176 termasuk batas 65.536 byte, penolakan 65.537 byte dan struktur NAL yang salah. Hasil sesi, video, Main10, receiver dan input lama sama. Chromium lulus 2/2 (b579a1fc-f549-446c-ae43-80de8c76b3e9) dan 38/38 (38a2e0e1-95ce-4f69-89a2-8bc15e9324eb).

Pada percobaan pertama setelah perbaikan, package-test.sh melaporkan 168/169. Tes 0009 AC-3 BUG-001 tentang peminta FIR baru menghasilkan DisconnectReason tag 2. Paket RTC dan skrip identik dengan basis 3306131. Pengulangan skrip lulus 169/169 beserta klien eksternal. Sepuluh pengulangan terpisah tes tersebut memakai mesin native tanpa cache semuanya lulus. Penyebab awal belum diketahui.
