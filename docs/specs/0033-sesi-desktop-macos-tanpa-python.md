# 0033. Sesi desktop macOS tanpa Python

GA · [Scope](../scope/0033-sesi-desktop-macos-tanpa-python.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Pengguna memilih 17 atau 42 di Viewer. Perubahan terlihat di jendela uji milik Host dan kembali sebagai piksel video melalui satu sesi WebRTC IPv4 lokal.

## Context

Mode `--video` pada 0032 mengirim dua gambar acuan. Itu membuktikan jalur dekode dan render tetapi belum membuktikan bahwa pilihan mengubah jendela yang ditangkap.

## Requirements

* AC-1. Bangun dua program Blood di macOS arm64 dari salinan sumber bersih tanpa cache dependensi lokal, Python, aiortc atau jembatan. Periksa titik masuk, dependensi dan pohon proses. Alat regresi lama tetap terpisah.
* AC-2. Tangkap hanya jendela uji bergerak yang dipilih Host dengan ScreenCaptureKit. Enkode H.264 lewat VideoToolbox. Buktikan gerakan dari perubahan piksel di Viewer sebelum memilih. Hanya SDP lewat direktori privat.
* AC-3. Setelah pilihan melalui kanal input versi 1, cocokkan angka hasil render Metal dengan pilihan dan balasan. Uji 17 dan 42 pada sesi berbeda, mulai lagi dari 00. Tolak hasil yang salah dan buktikan pelepasan port dan sumber daya.
* AC-4. Uji penolakan izin dan penutupan jendela saat aktif. Hentikan tangkapan dan pengiriman secara terbatas tanpa memilih sumber lain. Bedakan simulasi penolakan dari perubahan izin sistem.
* AC-5. Lulus blood check, blood test tanpa cache dan semua regresi macOS dalam [laporan 0032](../scope/0032-viewer-macos-menampilkan-video-dan-input/test-report.md).

## Decision

Tambahkan mode desktop di samping mode acuan. Host membuat satu jendela AppKit dengan digit dan penanda bergerak, memilih berdasarkan identitas jendela sendiri dan membatasi filter ke jendela itu. Sumber angka hanya keadaan pilihan Host dalam memori. Viewer memakai tombol dan pemeriksaan piksel terpisah dari teks balasan. Satu pilihan per sesi.

Blood mengendalikan SDP, polling, input dan pengiriman. Adapter lokal mengurus siklus hidup jendela, tangkapan dan encoder. Batasi pekerjaan tertunda, salin data sebelum pemilik melepas buffer, gunakan waktu RTP yang meningkat dan gambar yang bisa didekode setelah melewatkan frame. Saat gagal atau tutup, hentikan penerimaan callback baru, selesaikan pekerjaan aktif dan lepaskan sesi. Batasi waktu tunggu tiap sesi. Jangan simpan tangkapan atau mengirimkannya lewat pipa.

Mode `--desktop` memilih PID Host dan windowID yang dibuatnya. Abaikan kursor, bayangan dan jendela anak. Gunakan 120 × 80 dengan SPS, PPS dan satu IDR per gambar. Tunggu dua posisi penanda berbeda saat 00. Terima 00 yang masih dalam perjalanan setelah klik hingga tenggat. Periksa kedua port dari SDP dengan bind ulang. Gunakan HOME dan BLOOD_PKG_CACHE baru serta CMake native untuk tes bersih.

## Options considered

Mengganti gambar acuan langsung akan menghilangkan pengujian kegagalan deterministik. Menangkap seluruh layar dapat menyertakan konten pribadi. Mode terpisah menjaga jalur pengirim lama dan API RTC.

## Build plan

1. Hubungkan satu jendela ke Viewer melalui sesi lokal sampai pilihan pertama teramati (AC-2, AC-3).
2. Uji gerakan, pilihan berbeda, buka ulang, kegagalan dan pelepasan (AC-3, AC-4).
3. Audit build dan proses bersih, jalankan regresi, ulas seluruh diff dan ulangi tes akhir (AC-1, AC-5).

## Consequences

Memerlukan sesi grafis macOS dan izin tangkapan yang berlaku. Balikkan commit 0033 dan jalankan kembali pengujian Viewer untuk kembali ke jalur acuan. Pengukuran 1080p60 masuk 0038.

* [x] Accepted setelah verifikasi macOS
