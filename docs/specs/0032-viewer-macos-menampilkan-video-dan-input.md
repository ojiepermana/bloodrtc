# 0032. Viewer macOS menampilkan video dan input

Beta · [Scope](../scope/0032-viewer-macos-menampilkan-video-dan-input.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Pengguna memilih 17 atau 42 di Viewer. Host mengirim gambar H.264 berisi digit pilihan. Viewer menampilkan hasil dekode dan memeriksa kesesuaiannya dengan balasan kanal input.

## Context

0031 memeriksa byte dan membedakan paritas dengan warna. Dua angka berbeda bisa memiliki paritas sama. Bukti 0032 harus berasal dari piksel. Tangkapan jendela bergerak dan pemeriksaan lingkungan bersih masuk 0033.

## Requirements

* AC-1. Dua program Blood memakai satu koneksi IPv4 lokal per sesi. Hanya SDP lewat direktori privat. Tampilkan gambar awal kecil dan sediakan pilihan di Blood UI. Uji otomatis memakai jalur pemilihan yang sama.
* AC-2. Host menentukan gambar dari pesan input versi 1. Untuk 17 dan 42, cocokkan digit pada piksel video yang ditampilkan dengan pilihan dan balasan persis, apa pun urutan kedatangannya. Tolak gambar atau balasan yang salah.
* AC-3. Ubah SPS/PPS atau resolusi dengan IDR dalam sesi. Periksa dimensi dan warna hasil baru. Jaga umur data hingga dekode dan pembacaan GPU selesai. Tutup jendela, buka sesi lain dan pastikan gambar lama tidak dipakai.
* AC-4. Uji kegagalan dekode serta tampilan lambat. Buktikan layanan RTC dan balasan tetap berjalan ketika gambar belum tersedia. Batasi pekerjaan tertunda dan waktu tunggu. Hentikan sesi tanpa mengakses sumber daya yang sudah dilepas.
* AC-5. Jalankan blood check, blood test tanpa cache, uji dua aplikasi, sesi, receiver, video termasuk Main10, paket, Host dan Chromium pengirim di macOS arm64.

## Decision

Tambahkan mode aplikasi untuk gambar acuan bernomor. Pertahankan mode 0031, perilaku pengirim serta API publik RTC. Host menyimpan contoh H.264 kecil yang sudah dikodekan. Viewer tidak menerima nomor dari Host melalui jalur lain. Satu pilihan per sesi mengikuti protokol 0030. Pilihan otomatis hanya menggantikan tindakan pengguna.

Loop Blood mengendalikan negosiasi, polling, permintaan dan pemeriksaan balasan. Ambil frame utuh melalui take_receiver_frame. Adapter lokal Viewer menyalin data sebelum keluar dari FFI, memisahkan dekode VideoToolbox dari polling dan mengganti konfigurasi pada perubahan parameter. Pisahkan hasil tiap sesi dan setiap konfigurasi. Batasi antrean. Lepas sumber tekstur setelah GPU selesai. Jalur tampilan memakai Metal dan Blood UI. Periksa digit dari bidang gambar tanpa label UI. Kesalahan media tidak boleh dihitung sebagai tampilan berhasil.

Gunakan tekstur eksternal Blood UI dengan BGRA. Untuk unggahan salinan, Blood UI memiliki tekstur setelah unggah. Jika mengikat pixel buffer langsung, Viewer menahan referensi sampai render selesai. Baca kembali piksel area video sesudah render pada mode uji. Pisahkan pemilik polling RTC dari operasi UI yang dapat menunggu GPU. Saat tutup, batalkan pekerjaan baru, akhiri polling dan kosongkan slot dengan aman. Uji penutupan awal, pekerjaan tertunda dan hilangnya media dengan tenggat terbatas.

## Options considered

Menulis label dari balasan di atas gambar dapat meluluskan video yang rusak. Menaruh decoder di RTC akan mengikat pustaka transport ke platform aplikasi.

## Build plan

1. Hubungkan gambar awal, pilihan dan gambar balasan melalui sesi yang sama. Verifikasi digit dan jalur negatif (AC-1, AC-2).
2. Uji konfigurasi baru, penutupan dan pembukaan ulang, kesalahan media dan keterlambatan (AC-3, AC-4).
3. Ulangi regresi pengirim, ulas seluruh diff dan jalankan tes akhir (AC-5).

## Consequences

Tidak ada migrasi. Balikkan commit 0032 dan ulangi uji 0031 untuk kembali ke pemeriksaan byte. Bukti penyajian GPU tidak mengukur waktu panel fisik atau kinerja 1080p60.

* [x] Accepted setelah verifikasi macOS
