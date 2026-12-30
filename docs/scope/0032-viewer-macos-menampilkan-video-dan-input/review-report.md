# Ulasan 0032, main, 2026-12-28

**Putusan terkini** [Approve with nits](#ulasan-kedua). Kedua temuan Major pada ulasan pertama sudah ditutup.

## Ulasan pertama

**Peninjau** Subagen independen gpt-6.3-astra. Sol (gpt-6.2-sol) menulis implementasi dan tes. Astra menyusun spesifikasi dan laporan verifikasi.

**Cakupan** Seluruh 20 berkas sebelum commit terhadap `33061317f186317c711d9b7544aa1a68a5f1b798`, pohon indeks `5c4e8e7378da4dcb281a791b485003166b762d1e`. Sebelum penulisan laporan ini tidak ada perubahan di luar indeks atau berkas baru yang belum terlacak.

**Verdict** Changes requested

## Ringkasan

Viewer membaca digit dari hasil render Metal dan mencocokkannya dengan balasan RTC. Pengujian macOS lulus untuk kedua pilihan, pergantian ukuran dan pembukaan ulang. AC-4 masih bermasalah jika dekode gagal sebelum balasan tiba. Pemeriksaan struktur data sebelum FFI juga perlu uji penolakan langsung.

## Major

### 🟠 Kegagalan dekode membatalkan balasan yang masih ditunggu, `apps/desktop/viewer/video.blood:71`

**Masalah** Setelah pilihan terkirim, kegagalan penyerahan gambar atau dekode langsung mengakhiri `display` di `apps/desktop/viewer/display.blood:106` atau baris 121. Pemanggil menutup antrean dan membatalkan tugas jaringan. Jika gambar rusak tiba dahulu, tugas penerima berhenti sebelum memproses balasan yang tertunda. Mode `invalid` di `apps/desktop/host/input.blood:78` mengantrekan konfirmasi lebih dahulu. Uji di `tests/e2e/viewer-macos.sh:78` hanya mewajibkan pesan kegagalan dekode.

**Dampak** AC-4 mengharuskan layanan jaringan tetap berjalan ketika dekode gagal. Dalam urutan ini Host sudah menerapkan pilihan, tetapi Viewer kehilangan konfirmasi meskipun kanal masih berfungsi.

**Saran** Catat kegagalan media setelah pilihan terkirim dan terus layani jaringan hingga konfirmasi diperiksa, jaringan gagal, pengguna menutup jendela atau tenggat tercapai. Pertahankan kegagalan akhir Viewer. Tambahkan kasus gambar rusak disusul konfirmasi tertunda. Periksa urutan pesan kegagalan dekode lalu verifikasi konfirmasi, keluaran sukses kosong dan kode keluar 1.

### 🟠 Jalur penolakan sebelum masuk VideoToolbox belum diuji, `apps/desktop/viewer/picture.blood:23`

**Masalah** Kasus `invalid` menyertakan SPS, PPS dan IDR dengan urutan dan awalan yang lolos `submit`. Kegagalannya baru terjadi di decoder. Tes unit 0032 hanya memeriksa piksel. Belum ada uji untuk batas 65.536 byte, penanda keyframe, urutan atau kelengkapan ketiga NAL serta penolakan NAL tambahan.

**Dampak** Perubahan pada pemeriksaan panjang atau pencarian awalan dapat meneruskan potongan salah ke FFI tanpa menggagalkan tes yang ada.

**Saran** Uji pemisahan Annex B secara langsung. Sertakan contoh tepat di batas dan satu byte di atasnya, data terpotong atau kosong, jenis NAL salah, NAL tambahan dan keyframe palsu. Fungsi murni yang menghasilkan rentang tiga NAL dapat diuji tanpa memanggil decoder.

## Minor

### 🟡 Pengujian tutup tidak memastikan decoder masih aktif, `apps/desktop/viewer/display.blood:107`

**Masalah** `hold` menunda konsumsi hasil di UI. Log penutupan hanya memeriksa `job != 0`. Pekerja VideoToolbox mungkin sudah selesai dan melepaskan referensinya sebelum jendela ditutup.

**Dampak** Uji membuktikan penutupan dengan hasil yang belum diambil. Urutan pelepasan ketika referensi UI dilepas lebih dahulu belum terbukti.

**Saran** Gunakan sinkronisasi khusus uji untuk menahan pekerja saat referensi UI dilepas, lalu pastikan pekerja menuntaskan pembersihan. Jika pengujian itu ditunda, batasi klaim laporan pada pekerjaan yang belum diambil UI.

## Kekuatan

* Kedua gambar balasan memiliki latar, dimensi dan waktu RTP yang sama. Pemeriksaan 96 sel pada area video membedakan angka secara mandiri. Uji gambar tertukar juga menguji ketepatan pemeriksaan itu.
* Adapter menyalin data masukan dan memiliki referensi terpisah untuk pekerja dan UI. Implementasi Blood UI pada revisi terkunci menahan pixel buffer lewat tekstur eksternal. Paket RTC dan jalur Host tanpa argumen tetap utuh.

## Cakupan uji

Saya menjalankan `git diff --cached --check 3306131`, `sh -n tests/e2e/viewer-macos.sh`, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (174/174) dan `tests/e2e/viewer-macos.sh`. Semuanya lulus. Saat `invalid`, catatan menunjukkan `Receipt verified 17` sebelum `Decode failed`. Temuan untuk urutan sebaliknya berasal dari penelusuran kode. Hasil regresi pengirim dan Chromium mengacu pada [laporan verifikasi](development-report.md).

## Ulasan kedua

**Peninjau** Subagen independen gpt-6.3-astra. Sol (gpt-6.2-sol) menulis kode, pengujian dan perbaikan. Astra memimpin dan menyusun dokumen.

**Cakupan** Seluruh 21 berkas sebelum commit pada main terhadap `33061317f186317c711d9b7544aa1a68a5f1b798`, pohon indeks `32a210d8d4dc285fa3d7bc635cc3d35781f92535`. Sebelum pembaruan laporan ini, tidak ada perubahan di luar indeks maupun berkas baru yang belum terlacak.

**Verdict** Approve with nits

### Ringkasan

Kedua temuan Major sudah diperbaiki dan teruji. Viewer tetap melayani konfirmasi yang terlambat ketika dekode balasan gagal dan selalu menggagalkan sesi tersebut. Fungsi `reference_offsets` kini memeriksa struktur Annex B sebelum pemanggilan FFI dan memiliki tes batas tersendiri. Perubahan mempertahankan jalur pengirim dan API RTC.

### Minor

#### 🟡 Urutan pelepasan saat tutup belum dipastikan, `apps/desktop/viewer/display.blood:108`

**Masalah** Batas uji penutupan pada ulasan pertama masih berlaku. Opsi `close` menahan konsumsi hasil di UI, sedangkan pekerja dapat selesai lebih dahulu.

**Dampak** Uji ini membuktikan penghentian tanpa sukses palsu saat hasil belum diambil. Urutan saat pekerja menjadi pemilik terakhir belum diuji secara deterministik. Laporan verifikasi sudah membatasi klaim dengan tepat.

**Saran** Ketika memperluas decoder, tambahkan sinkronisasi uji untuk melepas referensi UI lebih dulu lalu periksa pembersihan terakhir oleh pekerja.

### Nits

* ⚪ `docs/specs/index.md:3` dan `docs/scope/index.md:95` masih merangkum keadaan sebelum 0032. Saat menutup scope, selaraskan jumlah spesifikasi, status dan jumlah scope selesai dengan tabel.

### Kekuatan

* Uji `invalid-late` memeriksa urutan kegagalan dekode, penerimaan konfirmasi dan kegagalan sesi, beserta kode keluar dan ketiadaan keluaran sukses.
* Satu tugas memiliki RTC dan mengirim gambar melalui antrean berkapasitas satu. Adapter memiliki salinan sampel dan dua referensi terpisah. Header SDK VideoToolbox mengonfirmasi callback selesai sebelum fungsi dekode dengan flag nol kembali. Implementasi Metal pada revisi Blood UI terkunci menahan pixel buffer selama tekstur dipakai.

### Cakupan uji

Saya menjalankan `git diff --cached --check 3306131`, `sh -n tests/e2e/viewer-macos.sh`, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (176/176), `tests/e2e/viewer-macos.sh` dan `tests/e2e/input-macos.sh` pada macOS. Seluruhnya keluar 0. Tes unit mencakup batas 65.536 dan 65.537 byte, seluruh pemotongan contoh, keyframe palsu, urutan, tipe, awalan dan jumlah NAL.

Dua sesi berturut-turut memverifikasi 00 biru ukuran 96 × 64, kemudian 17 dan 42 pada 120 × 80. Uji tampilan lambat menerima konfirmasi selama jeda. Uji gambar salah, konfirmasi salah, kedua urutan kegagalan dekode, penutupan dan gambar hilang lulus. Pada `invalid-late`, Viewer mencatat `Decode failed`, `Receipt verified 17`, lalu `Viewer session failed`, keluar 1 dan tidak menulis hasil sukses. Sesi lama tetap mencocokkan IDR dan P untuk 17 dan 42. Regresi pengirim lainnya, termasuk pengulangan tes FIR, mengacu pada [laporan verifikasi](development-report.md).
