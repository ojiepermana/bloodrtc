# Verifikasi 0036 di macOS arm64

Astra memimpin dari main di 9cd3137. Subagen Astra memeriksa batas desain. Sol (gpt-6.2-sol high) menulis implementasi dan tes sebagai tugas terkoordinasi. Pengirim tetap memakai riwayat, laju dan pembentukan paket RTX yang ada. Perubahan bersama meliputi render SDP, pemasangan SRTP dan gerbang peran untuk NACK.

## Bukti runtime

* AC-1. Tes receiver memeriksa jawaban 96 dan 97, apt=96, FID dan penolakan atomik. Profil 0035 tanpa RTX tetap menerima IDR sesudah kehilangan.
* AC-2. Tes 0036 pada receiver_video_tests.blood mengirim tiga fragmen dengan MTU 60. Soket menahan nomor 0 di antara 65535 dan 1. Poll pengirim membaca satu NACK untuk 0, mengirim satu RTX PT 97 pada SSRC FID kedua, urutan luar 65535, urutan asli 0 dan waktu 90000. Pemeriksaan byte frame sebelum 500 ms dan pengambilan kedua yang kosong lulus dalam kedua urutan. Kehilangan awal 1, sisa 0, perbaikan 1 jika RTX lebih dulu dan 0 jika asli lebih dulu.
* AC-3. Tes receiver_feedback_tests.blood membaca 18 celah dari dua pasangan PID dan BLP dalam compound SRTCP. Tidak ada kiriman ulang dalam tiga poll berikutnya. RR menghitung hanya RTP asli. Tes juga menolak sumber, tipe, nomor, waktu, marker, padding, replay dan autentikasi yang tidak sesuai.
* AC-4. Riwayat kosong menghasilkan RequestKeyframe tanpa RTX. Pada usia buatan 500 ms, paket terlambat tidak menghidupkan gambar kembali. Sisa menjadi 1 dan IDR baru diterima dalam sesi sama. Fixture session membuktikan UDP tertunda dicoba kembali tanpa memperpanjang tenggat.

## Koreksi saat pengembangan

Uji 0029 sempat gagal karena NACK untuk nomor 2 mendahului injeksi ulang RR. Tes kini membaca keduanya, memeriksa replay RR dan mencocokkan permintaan 2. Fixture waktu juga menyalin nilai sebelum poll agar referensi Blood tidak melintasi mutasi.

## AC-5

Semua perintah pada [rangkaian tes](test-report.md) keluar 0 pada verifikasi ulang. Blood check lulus, workspace tanpa cache 205/205, sesi 22/22, video 28/28 dan Main 10 29/29 (Y=513), paket 197/197 serta konsumen eksternal. Dua proses melaporkan satu RR. Pilihan 17 dan 42 cocok. Viewer pulih pada IDR 96000 lewat Metal. Desktop lulus termasuk pemakaian ulang port. Transport C lulus lima kelompok. Chromium 161.0.8219.4 lulus 2/2 Host dan 38/38 IPv4 dengan run 1d613e15-a6b0-4355-9c71-32716bdd8d6b dan 5c90ba4d-006d-4118-bf1c-614b8157bf2a.

## Perbaikan R1

Sol menambah dua tes AC-3 tanpa perubahan produksi. Satu NACK meminta 102 dan 103. RTX 103, asli 103 lalu RTX 102 menghasilkan dua frame sesuai byte pada 90000 dan 93000, dua perbaikan dan nol kehilangan sisa. Pada antrean sintetis 262144 byte, penolakan RTX mempertahankan dua celah dan seluruh isi antrean. Pemeriksaan ulang blood check, BLOOD_NO_VERDICT_CACHE=1 blood test (207/207) dan scripts/package-test.sh (199/199 serta konsumen eksternal) keluar 0.

## Perbaikan R2

Nomor awal RTX pada tes pengiriman terbalik ditetapkan 200 agar urutan luar tidak melintasi putaran secara acak. Tes putaran terpisah tetap ada. Blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test lulus 207/207. Uji paket lulus 199/199 beserta konsumen eksternal. Kode produksi tetap sama.
