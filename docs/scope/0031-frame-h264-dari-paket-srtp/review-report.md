# Ulasan 0031, main, 2026-12-28

**Verdict** Approve

**Peninjau** Subagen independen gpt-6.3-astra. Sol (gpt-6.2-sol) menulis kode, skrip dan tes. Astra menyusun spesifikasi dan bukti verifikasi.

**Cakupan** Seluruh 20 berkas dalam indeks terhadap `a6237d2dbbf554230f352468f6e4e7d18bbe6c9a`, tree `3245d733c81b8cea031ad75e5ce767494793ca74`. Tidak ada perubahan terlacak di luar indeks. Satu-satunya berkas baru di luar indeks adalah laporan ulasan ini.

## Ringkasan

Receiver menyerahkan satu gambar H.264 lengkap setelah pemeriksaan jalur, persetujuan dan SRTP. Viewer membandingkan gambar awal dan hasil pilihan sambil memproses konfirmasi pada sesi yang sama. Keempat temuan sebelumnya selesai dan saya tidak menemukan masalah baru dalam cakupan macOS 0031.

## Pemeriksaan ulang temuan

| Temuan awal | Bukti penyelesaian |
| --- | --- |
| Major · Izin habis sebelum pengambilan | `packages/rtc/receiver_video_tests.blood:219` menyiapkan hasil segar dan rakitan aktif. Setelah izin habis dalam fase Connected, pengambilan mengosongkan keduanya. Poll melaporkan ConsentExpired sekali lalu Closed. |
| Major · Batas lanjutan FU-A | `packages/rtc/receiver_video_tests.blood:174` menghitung 1.023 muatan × 4.096 byte, lima byte awalan dan header, lalu 4.091 byte penutup. Tes memeriksa byte terakhir tepat pada 4 MiB, penolakan satu byte lebih beserta ekor gambar dan pemulihan pada waktu RTP berikutnya. |
| Minor · Acuan salah pada Viewer | `apps/desktop/viewer/main_tests.blood:19` menerima gambar untuk 42 lalu menolaknya untuk 17. Tiga pengujian berikutnya masing-masing mengubah waktu, penanda keyframe dan byte terakhir. |
| Minor · Angka uji adapter | [BUG-001](bugs/BUG-001.md) memisahkan pengujian arsip dan workspace awal dari hasil sesudah tes pembersihan buffer masuk filter receiver. |

## Kekuatan

* Pengambilan hasil memindahkan kepemilikan byte tanpa mengubah kontrak Event. Pengujian terhadap pengirim lama memeriksa byte setelah penutupan serta perputaran nomor urut dan waktu RTP.
* Perbandingan byte skrip `scripts/video-test.sh` dengan versi basis setelah substitusi nama `Receiver` menjadi `VideoTestReceiver` menghasilkan berkas identik. Perubahan sejak ulasan pertama hanya menyentuh tes dan laporan.

## Cakupan uji

Saya menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0031` (14/14), `tests/e2e/input-macos.sh` (17 dan 42, masing-masing dengan IDR, gambar P dan balasan yang cocok) dan `scripts/video-test.sh --main10` (28/28, 128×96, Y 513). `git diff --cached --check` dan `sh -n` untuk kedua skrip lulus. Bukti paket, sesi dan Chromium merujuk pada [laporan verifikasi](development-report.md). Dekode dan tampilan di Viewer berada di luar cakupan 0031.

---

## Riwayat ulasan pertama sebelum perbaikan

**Peninjau** Subagen independen gpt-6.3-astra. Sol (gpt-6.2-sol) menulis kode dan tes. Koordinator Astra menyusun spesifikasi dan laporan verifikasi.

**Cakupan** Seluruh 19 berkas sebelum commit terhadap `a6237d2dbbf554230f352468f6e4e7d18bbe6c9a`, tree `083efb184dbbc505c4a1d9e728f649ece2c5d5a0`. Sebelum laporan ini ditulis, tidak ada perubahan di luar indeks atau berkas baru yang belum terdaftar.

**Verdict** Changes requested

## Ringkasan

Receiver merakit H.264 setelah pemeriksaan transport dan menyerahkan hasil sekali kepada aplikasi. Host dan Viewer memeriksa perubahan gambar dalam sesi input yang sama. Dua cabang penting perlu uji regresi khusus sebelum penggabungan, yaitu persetujuan yang habis menjelang pengambilan hasil dan batas kapasitas saat menyambung FU-A.

## Major

### 🟠 Persetujuan habis sesudah poll belum diuji, `packages/rtc/receiver.blood:157`

**Masalah** Tes di `packages/rtc/receiver_video_tests.blood:193` mencakup umur frame dan penutupan. Tes 0029 memeriksa kedaluwarsa persetujuan melalui poll. Belum ada tes yang mengambil frame berusia kurang dari 500 ms saat fase masih Connected tetapi izin ICE baru saja habis.

**Dampak** Menghapus pemeriksaan `deadlines` saat pengambilan tetap meloloskan tes tersebut dan memungkinkan aplikasi membaca frame saat jalur sudah kehilangan izin.

**Saran** Sisakan hasil lengkap dan rakitan aktif pada sesi loopback. Atur `ice.deadline` ke `Rtc.now()` dan panggil `take_receiver_frame` sebelum poll berikutnya. Periksa hasil kosong, kedua buffer dilepas dan poll tetap melaporkan satu `Disconnected(.ConsentExpired)` sebelum `Closed`.

### 🟠 Batas byte lanjutan FU-A belum diuji, `packages/rtc/receiver_video.blood:85`

**Masalah** Uji kapasitas di `packages/rtc/receiver_video_tests.blood:151` memakai NAL tunggal. Penambahan fragmen kedua dan berikutnya memakai perhitungan terpisah yang mengurangi dua byte header FU-A.

**Dampak** Kesalahan satu byte atau hilangnya pemeriksaan di jalur ini bisa meloloskan gambar di atas 4 MiB atau membuang gambar tepat pada batas. Tes kapasitas sekarang tetap lulus dalam kedua kasus itu.

**Saran** Lengkapi tes dengan FU-A berurutan yang mencapai tepat 4 MiB dan satu byte lebih pada fragmen terakhir, termasuk awalan Annex B dan header NAL hasil rekonstruksi. Periksa ukuran hasil sah, pembuangan sisa gambar yang melampaui batas dan pemulihan pada waktu RTP baru.

## Minor

### 🟡 Viewer hanya menerima acuan yang benar selama uji, `apps/desktop/viewer/main.blood:23`

**Masalah** Dua sesi di `tests/e2e/input-macos.sh:24` selalu memasangkan nomor dengan gambar yang cocok. Tes aplikasi di `apps/desktop/viewer/main_tests.blood:3` hanya menguji nomor dan konfirmasi.

**Dampak** Jika pembandingan byte pada Viewer terhapus, dua sesi masih dapat melaporkan hasil cocok meskipun aplikasi hanya memeriksa metadata.

**Saran** Tambahkan uji negatif `matches_sample` untuk gambar pilihan lain dengan metadata yang sama, perubahan satu byte, waktu RTP salah dan penanda keyframe salah.

### 🟡 Angka uji adapter perlu konteks waktu, `docs/scope/0031-frame-h264-dari-paket-srtp/bugs/BUG-001.md:5`

**Masalah** Laporan menyebut 26 dan 27 tes pada workspace. Pada tree yang diulas saya memperoleh 27 dan 28 karena filter `receiver` juga memilih tes 0031 di `packages/rtc/receiver_video_tests.blood:193`.

**Dampak** Pembaca sulit mencocokkan hasil perbaikan dengan [verifikasi AC-5](development-report.md).

**Saran** Tandai hasil lama sebagai pengujian sebelum seluruh tes 0031 tersedia dan pisahkan dari hasil akhir workspace.

## Kekuatan

* Status perakitan mempertahankan nomor urut dan waktu RTP setelah gambar dibuang. Tes menunjukkan bahwa ekor gambar yang rusak tidak dapat memulai ulang rakitan yang sama.
* Perbandingan byte dengan pengirim lama mencakup putaran nomor urut dan waktu RTP. Data yang sudah diserahkan tetap dapat dibaca setelah penutupan.
* Hasil penggantian `Receiver` menjadi `VideoTestReceiver` pada skrip dari basis Git identik dengan skrip yang diulas. Pengujian pengirim tetap utuh.

## Cakupan uji

Saya menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0031` (11/11), `scripts/video-test.sh` (27/27) dan versi `--main10` (28/28, 128×96, Y 513). Pemeriksaan `git diff --cached --check` serta `sh -n` pada kedua skrip lulus. Bukti dua proses, paket, sesi dan Chromium di macOS mengacu pada [laporan verifikasi](development-report.md).
