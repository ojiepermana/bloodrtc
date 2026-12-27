# Review, main, 2026-12-27

**Reviewed by**: gpt-6.2-sol high (review21, penulis memakai gpt-6.3-astra)

**Scope**: 16 berkas pada `main`, revisi `fe7abe2..d22f450`

**Verdict**: Approve with nits

## Ringkasan

Revisi menyiapkan hasil negosiasi dan teks SDP sebelum pemilik sesi menerapkan perubahan. Pemeriksaan terakhir mencakup penutupan, versi dan ukuran pesan yang masih tertunda. Bukti untuk lima kriteria penerimaan mendukung persetujuan dengan dua catatan kecil tentang pengujian.

## Minor

### 🟡 Parameter tambahan H.265 saat revisi, `sdp_media.blood:171`

**Masalah**. Uji revisi mengubah H.264 menjadi H.265. Kasus itu berhenti pada pemeriksaan codec sehingga belum menguji perbandingan jumlah parameter H.265 pada PT yang sama.

**Dampak**. Jika pemeriksaan jumlah parameter hilang, tawaran dengan batas baru seperti `tier-flag=1` bisa lolos saat semua parameter lama masih ada.

**Usulan**. Anda dapat memakai sesi Main10 dari uji penerima, mengubah urutan parameter dan memeriksa bahwa revisi berhasil. Kemudian tambahkan satu batas baru dan periksa `IncompatibleOffer` serta versi terakhir yang berhasil.

### 🟡 Konfirmasi sebagian pesan SCTP, `renegotiation_tests.blood:58`

**Masalah**. Uji memeriksa `Busy` sebelum peer membaca pesan 2.048 byte lalu menunggu konfirmasi lengkap. Uji belum memeriksa hasil saat hanya fragmen pertama sudah dikonfirmasi.

**Dampak**. Jika pengirim menyimpan panjang pesan hanya pada fragmen pertama, uji ini masih bisa lulus walaupun pengirim menerapkan batas 1.024 byte terlalu dini.

**Usulan**. Anda dapat memakai fixture SCTP untuk mengonfirmasi fragmen pertama saja. Periksa bahwa batas lama masih berlaku dan revisi menghasilkan `Busy` hingga konfirmasi terakhir tiba.

## Kekuatan

* Pemisahan `prepare_revision` dan `apply_revision` memudahkan pemeriksaan pembatalan saat versi berubah atau pemilik lain meminta penutupan.
* Penyedia SCTP menyimpan panjang asli pesan pada setiap fragmen dan memeriksa seluruh jendela pengirim di dalam satu kunci.

## Cakupan uji

Saya menjalankan `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `sh scripts/session-test.sh` dan `sh scripts/video-test.sh`. Semua perintah keluar 0. Hasilnya 133 tes Blood, 13 fixture sesi dan 20 fixture penerima lulus. Saya juga meninjau [laporan verifikasi](development-report.md).

* AC-1 dan AC-2. Penerima membaca paket Opus dan video serta bertukar pesan dua arah sepanjang enam revisi pada port yang sama. Jeda video membuang antrean dan aktivasi kembali memicu permintaan keyframe.
* AC-3. Tes mengubah MID, PT, codec, profil, RTX, ekstensi, umpan balik dan identitas transport. Revisi sah berikutnya masih memakai versi 3 sesudah penolakan.
* AC-4. Tes memeriksa antrean aplikasi dan jendela SCTP, penerimaan utuh 2.048 byte, penolakan 1.025 byte sesudah batas turun serta port nol untuk bagian aplikasi baru.
* AC-5. Fixture menahan publikasi hingga dua pemanggil meminta penutupan. Uji lain mencakup kegagalan serialisasi, pengiriman setelah persiapan dan versi yang sudah kedaluwarsa.

Pengembang menguji revisi langsung dengan dua peer Blood pada IPv4 lokal. Uji Chromium dalam laporan mencakup regresi koneksi awal.
