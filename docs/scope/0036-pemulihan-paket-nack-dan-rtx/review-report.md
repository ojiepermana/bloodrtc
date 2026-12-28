# Review, main, 2026-12-28

**Reviewed by**: GPT-6, subagen independen (penulis gpt-6.2-sol high)
**Scope**: 21 berkas di indeks main, dari `9cd3137` ke pohon `c30a7b005f4ca10e913a5b9bc1b47101e53a4bb9`
**Verdict**: Changes requested

## Summary

Receiver macOS menegosiasikan RTX dan memakai antrean H.264 yang sama untuk paket asli maupun perbaikan. Saya meninjau seluruh diff, termasuk dua berkas baru, terhadap Plan 07 dan spesifikasi 0034 sampai 0036. Pemeriksaan `git diff --cached --check 9cd3137` lulus dan tidak ada perubahan di luar indeks saat pemeriksaan. Bukti AC-3 masih kurang untuk perbaikan beberapa celah.

## Major

### 🟠 R1. RTX yang menunggu celah sebelumnya belum diuji, `packages/rtc/receiver_video.blood:317–324,361–373`

**Problem**: Tes 18 celah di `packages/rtc/receiver_feedback_tests.blood:275` berhenti setelah membaca NACK. Tes pemulihan di `packages/rtc/receiver_video_tests.blood:579` selalu mengisi nomor berikutnya secara langsung. Belum ada tes yang mengantrekan RTX sah saat nomor sebelumnya masih kosong, memeriksa marker lintas gambar atau menolak RTX yang melampaui kapasitas.

**Why it matters**: Kesalahan pada cabang ini dapat menghapus celah lain, menghitung perbaikan dua kali, atau menggugurkan gambar yang masih dapat dipulihkan. Tes satu celah tetap bisa lulus.

**Suggested fix**: Minta dua nomor hilang di batas gambar. Kirim perbaikan nomor kedua lebih dahulu, susulkan salinan asli dan lengkapi celah pertama. Periksa byte, marker, waktu, penghitung dan ketiadaan NACK berulang. Uji pula bahwa RTX yang tidak muat meninggalkan antrean dan penghitung tetap utuh.

## Strengths

- Validasi SDP kanonis mendahului perubahan sesi. Pemasangan dua SSRC mempertahankan pemisahan konteks RTP dan RTCP.
- Gerbang peran membatasi penanganan NACK ke pengirim. Riwayat, anggaran dan pembentukan RTX pengirim tetap sama.

## Test coverage

Ulasan statis mencocokkan tes dengan laporan pengembangan macOS. Tes mencakup perbaikan satu fragmen terenkripsi sebelum 500 ms dalam kedua urutan kedatangan, RR khusus RTP asli, profil tanpa RTX, riwayat kosong, pengiriman tertunda, replay dan pemulihan IDR. Tes akhir dijalankan terpisah setelah R1.

## Ulasan independen putaran kedua, main, 28 Desember 2026

**Pengulas** GPT-6, subagen independen. Penulis implementasi dan tes adalah gpt-6.2-sol high.

**Cakupan** Seluruh 22 berkas di indeks main dari `9cd3137` ke pohon `4bf2cda8f7a40d21f3114b8ac5c1d29ce95e5a09`, termasuk tiga berkas baru.

**Putusan** Disetujui dengan catatan kecil.

### Ringkasan

Saya membandingkan perubahan dengan Plan 07 serta spesifikasi 0034 sampai 0036 untuk macOS. R1 selesai dan tidak ada temuan yang menghalangi penggabungan. Pemeriksaan `git diff --cached --check 9cd3137` lulus dan sebelum penambahan ulasan ini tidak ada perubahan di luar indeks atau berkas baru yang belum dilacak.

### Temuan kecil

#### 🟡 R2. Nomor awal RTX pada tes urutan terbalik masih acak, `packages/rtc/receiver_video_tests.blood:650,671–676`

**Masalah** Tes mengatur nomor awal RTP asli saja. Jika nilai acak dari `packages/rtc/session.blood:189` adalah 65535, pengirim memakai nomor luar 65535 lalu 0 sesuai `packages/rtc/rtx.blood:112,150`. Tes menyerahkan nomor 0 lebih dulu.

**Dampak** Penerima belum melihat putaran pertama SSRC RTX. Pemeriksaan SRTP atas nomor 0 itu bisa gagal sebelum tes mencapai pemeriksaan antrean. Ini risiko yang terlihat dari kode, belum teramati dalam hasil tes.

**Saran** Tetapkan nomor awal RTX pada tes ini, misalnya 200, agar urutan terbalik selalu berada dalam putaran yang sama. Pertahankan pengujian putaran secara terpisah dan biarkan perilaku pengirim tetap sama.

### Kekuatan

* `packages/rtc/receiver.blood:90–118,196–226` memeriksa jawaban lengkap sebelum mengubah sesi dan memisahkan RTX dari pengukuran RTP asli. `packages/rtc/native/transport.c:747–799` memasang kedua sumber dalam konteks khusus RTP.
* `packages/rtc/receiver_feedback.blood:94–130` menandai permintaan sesudah kiriman berhasil. `packages/rtc/media.blood:255–258` membatasi penanganan NACK ke pengirim tanpa mengubah riwayat dan anggarannya.

### Cakupan tes dan penyelesaian R1

* `packages/rtc/receiver_video_tests.blood:643–702` menguji satu NACK untuk 102 dan 103, lalu RTX 103, asli 103 dan RTX 102. Tes memeriksa marker, dua hasil dengan byte dan waktu yang sesuai, dua perbaikan, nol kehilangan sisa dan tidak ada permintaan tambahan.
* `packages/rtc/receiver_video_tests.blood:704–726` memeriksa penolakan RTX pada antrean 262144 byte. Dua celah dan empat paket tetap tersedia sampai kedua perbaikan masuk berurutan.
* `packages/rtc/receiver_feedback_tests.blood:275–333`, `packages/rtc/receiver_tests.blood:124–159` dan `scripts/session-test.sh:274–299` mencakup pengemasan 18 celah, riwayat kosong, perbaikan terlambat, profil tanpa RTX dan pengiriman tertunda. Ulasan statis ini menggunakan bukti pengembangan setelah R1 sebanyak 207/207 tes workspace dan 199/199 tes paket. Tes akhir macOS merupakan tahap terpisah.

## Ulasan independen putaran ketiga, main, 28 Desember 2026

**Putusan** Disetujui. GPT-6 meninjau seluruh 22 berkas dari `9cd3137` ke pohon `5211491ba746b61b2a606ceb0bd930f64adc3980` terhadap Plan 07 dan spesifikasi 0034 sampai 0036 untuk macOS. Penulis implementasi dan tes adalah gpt-6.2-sol high. Pemeriksaan `git diff --cached --check 9cd3137` lulus. Ketiga berkas baru tercakup dan tidak ada perubahan di luar indeks sebelum catatan ini.

* R1 selesai. `packages/rtc/receiver_video_tests.blood:643–727` memeriksa dua celah lintas gambar, salinan asli yang menyusul dan penolakan RTX saat antrean penuh. Kedua gambar diperiksa sampai ke byte dan waktu RTP.
* R2 selesai. Baris 651 menetapkan urutan awal RTX 200. Ini satu-satunya perubahan pada kode dan tes sejak putaran kedua. Tes putaran nomor tetap terpisah di baris 579 dan `packages/rtc/scripts/transport_test.c:62–88`.
* Gerbang peran pengirim, RR untuk RTP asli dan pencatatan NACK setelah kiriman berhasil tetap konsisten. Ulasan statis ini mencocokkan bukti pengembangan 207/207 tes workspace dan 199/199 tes paket. Tes akhir macOS menyusul secara terpisah.
