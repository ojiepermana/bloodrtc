# 0039. Uji pemisahan RTC, Host dan Viewer

GA · [Scope](../scope/0039-uji-pemisahan-rtc-host-dan-viewer.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Keputusan dan uji penerimaan

1. **AC-1.** Ekspor hanya isi paket dari checkout yang diuji ke tiga repo Git sementara di luar workspace. Abaikan cache, artefak dan berkas lokal. Mulai dengan cache kosong. Siapkan native dari skrip RTC, periksa lisensi, jalankan check dan test mandiri tanpa cache putusan. Catat SHA RTC.
2. **AC-2.** Bangun Host dan Viewer secara mandiri terhadap SHA RTC yang sama. Buktikan dua tata letak Git, paket di akar dan di packages/rtc dengan path. Periksa lock, izin FFI, callback UI dan tes masing masing paket. Bandingkan sumber aplikasi sebelum dan sesudah migrasi. Hanya manifes, izin dan lock boleh berubah. Jangan membaca workspace atau sumber aplikasi lain saat build. Dokumentasikan penyiapan native pada dependensi yang dipilih.
3. **AC-3.** Ulangi sesi desktop 0033 dengan biner hasil pemisahan. Pada satu Mac arm64, cocokkan nomor pilihan Viewer, penerapan Host, ACK dan piksel H.264 lewat IPv4. Periksa penutupan, port dan sambung ulang. Pertahankan jalur native tanpa Python.
4. **AC-4.** Pisahkan versi API RTC dari format signaling lokal dan pesan pilihan v1. Uji contoh yang sama di kedua sisi. Buktikan pasangan dengan format signaling atau pilihan yang tidak cocok gagal dengan alasan spesifik sebelum penerapan input. Jangan mengubah protokol pengirim atau mengirim pilihan lewat berkas.
5. **AC-5.** Kembali ke workspace dan jalankan blood check, blood test tanpa cache, sesi desktop serta regresi pengirim macOS. Dokumentasikan cara mengulang, memilih revisi dan kembali ke versi sebelumnya. Jangan menerbitkan paket atau repo.

## Urutan

Satu tugas split memeriksa satu konsumsi Git dahulu lalu menambahkan aplikasi kedua, kedua bentuk repo dan kasus penolakan. Gunakan skrip integrasi di tests/e2e dan data acuan milik paket. Hindari salinan kode privat, tautan ke checkout, kebocoran SDP dan ketergantungan tersembunyi pada cache. Perubahan produk untuk diagnostik harus sama di workspace dan ekspor. Jika gagal, pertahankan dependensi anggota lokal dan ulangi tes 0033.

* [x] Accepted setelah verifikasi dan tes macOS

## Kontrak build dan kompatibilitas

Blood 0.0.23 menolak pemasangan layanan Host oleh program dalam dependensi Git. Pindahkan tiga driver pengirim ke anggota uji workspace dengan nama program tetap. Pertahankan demo RTC dan izinkan Stdio saat mengambil paket. Blood memeriksa hash seluruh cache, sehingga hasil penyiapan baru berupa include, lib dan licenses harus masuk snapshot Git lokal sebelum lock. Jangan menyunting cache. Gunakan dua commit sementara dengan tree paket identik, satu di akar dan satu di packages/rtc. Host dan Viewer harus mengunci commit yang sama pada setiap tata letak. Uji biner tersebut langsung tanpa membangun ulang dari workspace.

Signaling desktop v1 memakai tiga berkas SDP offer, request dan answer. Uji tawaran dengan format asing serta pesan pilihan dengan versi asing dari Viewer. Host harus melaporkan jenis ketidakcocokan sebelum mengubah pilihan atau membalas. Contoh v1 untuk 17 memakai [1,1,17] dan balasan [1,2,17]. Pisahkan dari format benchmark dan browser.
