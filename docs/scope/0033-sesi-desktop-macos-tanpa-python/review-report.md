# Ulasan 0033, main, 28 Desember 2026

## Ulasan pertama

**Peninjau** Subagen independen Astra (`gpt-6.3-astra`). Sol (`gpt-6.2-sol`) menulis kode dan tes. Astra memimpin, menyusun spesifikasi dan melakukan verifikasi.

**Cakupan** Seluruh 21 berkas sebelum commit terhadap `aec4fdd011f75f0e506569aa6e407c20e2597fdd`. Indeks cocok dengan pohon `6937f393a55c89198bae378ebdcec596aeb54b45`. Sebelum laporan ini, tidak ada perubahan di luar indeks atau berkas baru yang belum terlacak.

**Putusan** Perlu perbaikan. Dua temuan besar masih terbuka. Keduanya perlu diuji dan diulas kembali sebelum penggabungan.

## Ringkasan

Enam sesi macOS membuktikan gerakan sebelum klik, perubahan digit sesuai pilihan dan penolakan hasil yang keliru. Ada dua celah pada bukti pelepasan tangkapan dan pengujian konversi video di Host. Jalur pengirim lama tetap terpisah.

## Temuan besar

### 🟠 Kegagalan menghentikan tangkapan dapat dilaporkan sebagai keberhasilan, `apps/desktop/host/native/desktop.m:247`

**Masalah** Callback `stopCaptureWithCompletionHandler` selalu memberi sinyal tanpa membaca `NSError`. Header `SCStream.h` pada SDK setempat menyebutkan bahwa parameter itu melaporkan kegagalan penghentian. Jika callback membawa galat sebelum batas satu detik dan `removeStreamOutput` berhasil, `desktop_release` tetap mengembalikan 1. Clang dengan `-Wall -Wextra` juga menandai parameter yang diabaikan ini.

**Dampak** Host mencetak `Capture released` di `apps/desktop/host/desktop.blood:21` dan bisa keluar sukses sesudah pilihan normal. Uji di `tests/e2e/desktop-macos.sh:84` menerima hasil tersebut. Bind ulang sesudah proses berakhir hanya memeriksa port. Bukti AC-3 dan AC-4 belum membedakan keberhasilan penghentian dari kegagalan yang dilaporkan sistem.

**Saran dan tindak lanjut** Simpan hasil callback dengan aman sampai penantian selesai. Terus lepaskan keluaran, encoder dan jendela pada semua jalur. Bedakan aliran yang sudah berhenti dari kegagalan penghentian yang tak terduga. Tambahkan simulasi galat saat penghentian sesi aktif dan periksa kode keluar Host, ketiadaan pesan sukses serta bind ulang. Pertahankan kasus jendela ditutup dan penolakan izin.

### 🟠 Cabang penolakan pada konversi H.264 belum diuji, `apps/desktop/host/native/desktop.m:33`

**Masalah** Fungsi baru `accessUnit` membaca panjang NAL dari AVCC, menyisipkan SPS dan PPS, memilih satu IDR dan membatasi ukuran hasil. Enam sesi memakai keluaran encoder biasa. Kasus `wrong-picture` mengubah digit di jendela sehingga data terenkode tetap sah. Tes `reference_offsets` di Viewer baru berjalan pada Annex B setelah konversi.

**Dampak** Kesalahan menghitung sisa data atau batas setelah menambah awalan dan parameter bisa melewati seluruh tes. Pemeriksaan ini menentukan apakah Host menyerahkan satu gambar utuh dalam kapasitas 65.536 byte ke Blood atau menghentikan aliran.

**Saran dan tindak lanjut** Uji fungsi produksi di Host dengan sampel CoreMedia buatan atau pisahkan pemeriksaan data agar dapat diuji langsung. Cocokkan byte keluaran yang sah, termasuk penyaringan SEI. Uji hasil tepat 65.536 byte dan satu byte lebih besar, panjang nol atau melebihi sisa, data terpotong serta IDR hilang atau ganda. Sertakan uji ini pada jalur pengujian macOS tanpa Python.

## Kekuatan

* Host memeriksa PID dan ID jendela sebelum membuat filter satu jendela. Antrean serial, satu pekerjaan enkode dan satu slot gambar membatasi pekerjaan tertunda.
* Viewer memeriksa 96 sel dari area video hasil render Metal secara terpisah dari konfirmasi. Tombol baru aktif sesudah dua posisi penanda terlihat. Uji pilihan 42 menerima tiga gambar 00 sesudah klik sebelum digit berubah.
* Paket RTC dan skrip pengirim tidak berubah. Host mempertahankan jalur tanpa argumen, serta MTU 60 untuk `--input` dan `--video`.

## Cakupan pengujian

Saya menjalankan `git diff --cached --check aec4fdd`, `sh -n` pada kedua skrip baru, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` dan `tests/e2e/desktop-macos.sh` di macOS 27.3.1 arm64 dengan Blood 0.0.23. Seluruh perintah keluar 0. Sebanyak 177 dari 177 tes lulus.

Kedua sesi sukses memverifikasi 17 dan 42 pada 120 × 80. Viewer menolak gambar salah dan konfirmasi salah. Host berhenti setelah tiga gambar ketika jendela ditutup dan nol gambar pada simulasi penolakan izin. Kedua belas bind ulang berhasil. Pengujian tidak mengubah izin sistem. Temuan tentang galat penghentian berasal dari penelusuran kode. Bukti build bersih dan regresi Chromium mengacu pada [laporan verifikasi](development-report.md).

## Ulasan kedua, 28 Desember 2026

**Peninjau** Subagen baru Astra (`gpt-6.3-astra`). Sol (`gpt-6.2-sol`) menulis aplikasi, perbaikan dan tes. Leader Astra menyusun spesifikasi dan memimpin verifikasi.

**Cakupan** Saya membaca seluruh 23 berkas dalam `git diff --cached aec4fdd` terhadap basis ulasan pertama. Pohon indeks adalah `30b8b319ea254e38022786a702ba3c82b986796d`. Sebelum tambahan laporan ini, `git diff --name-only` dan `git ls-files --others --exclude-standard` kosong.

**Putusan** Approve with nits. Kedua temuan besar sudah ditutup. Satu catatan kecil tentang persyaratan macOS dapat diselesaikan pada tahap dokumentasi.

### Disposisi temuan sebelumnya

1. **Penghentian tangkapan, selesai.** Di `apps/desktop/host/native/desktop.m:240`, Host membedakan aliran yang telah berhenti dari kegagalan enkode. Host membaca hasil callback hanya setelah menerima sinyal. Galat atau tenggat satu detik membuat hasil pelepasan gagal. Pembersihan keluaran, encoder dan jendela tetap berjalan. Pada uji `stop-error`, Viewer mengonfirmasi dan merender 42. Host keluar 1 dengan `Capture release failed`, tanpa `Capture released` maupun `Host applied`. Kedua port 65291 dan 51230 bisa dipakai kembali.
2. **Konversi H.264, selesai.** Di `tests/e2e/desktop-access-unit.m:23`, sampel CoreMedia memanggil fungsi produksi `accessUnit`. Tes mencocokkan byte SPS, PPS dan IDR, penyaringan SEI serta hasil tepat 65.536 byte. Tes menolak 65.537 byte, panjang nol atau melebihi sisa, header terpotong serta IDR hilang atau ganda. Skrip desktop menjalankan tes ini dan skrip build bersih menyertakannya.

### Temuan kecil

#### 🟡 Versi minimum API tangkapan belum disebutkan, `apps/desktop/host/README.md:32` dan `apps/desktop/viewer/README.md:35`

**Masalah** Kedua panduan menyebut macOS arm64. Di `apps/desktop/host/native/desktop.m:195`, pencarian jendela memakai API yang menurut `SCShareableContent.h:159` di SDK setempat tersedia mulai macOS 14.4. Clang memberi peringatan untuk target 14.3. Pemeriksaan sintaks dengan `-Werror -Wunguarded-availability` lulus untuk target 14.4.

**Dampak** Pembaca dengan Mac arm64 versi lama dapat mencoba mode yang memerlukan API lebih baru.

**Saran dan tindak lanjut** Cantumkan kebutuhan API macOS 14.4 dan SDK yang menyediakannya pada petunjuk desktop. Pertahankan versi yang benar-benar diuji secara terpisah. Catatan ini sudah disampaikan kepada Leader untuk dokumentasi akhir.

### Kekuatan dan bukti uji

Host membatasi sumber lewat PID dan ID jendela, menahan satu pekerjaan enkode dan menyalin hasil sebelum dikirim. Viewer memisahkan pemeriksaan digit dan gerakan dari pemeriksaan balasan. Mode lama mempertahankan jalur tanpa argumen serta MTU 60 untuk `--input` dan `--video`. Paket RTC dan skrip pengirim tidak berubah.

Di macOS 27.3.1 arm64 dengan Blood 0.0.23, saya menjalankan `git diff --cached --check aec4fdd`, `sh -n` pada kedua skrip desktop, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` dan `tests/e2e/desktop-macos.sh`. Semua keluar 0. Sebanyak 177 dari 177 tes Blood, uji CoreMedia, tujuh sesi desktop dan 14 bind ulang lulus. Viewer memeriksa kedua posisi penanda 00 sebelum memilih, menerima tiga gambar 00 dalam perjalanan sebelum 42, serta menolak gambar dan balasan yang keliru. Penutupan jendela menghentikan tangkapan setelah tiga gambar dan simulasi penolakan izin menghentikannya pada nol gambar.

Pemeriksaan proses mengambil sampel saat kedua aplikasi aktif. Penolakan izin dan galat penghentian disimulasikan. Saya tidak mengubah izin sistem. Bukti build bersih dan regresi pengirim mengikuti [laporan verifikasi](development-report.md).

Pada pengulangan terpisah setelah menulis ulasan, satu tes lama di `packages/rtc/receiver_transport_tests.blood:435` (0030, ACK awal di belakang celah TSN) menghasilkan `RtcError` tag 1. Hasil saat itu 176 dari 177. Pengulangan tunggal dengan mesin native lalu pengulangan seluruh tes tanpa cache lulus, masing-masing 1 dari 1 dan 177 dari 177. Sebab kegagalan sesaat belum diketahui. Berkas RTC tersebut tidak berubah dalam diff ini. Leader sudah menerima catatan untuk uji akhir.
