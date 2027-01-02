# Pengembangan dan verifikasi 0039

Astra memimpin tugas split dari main `3474e15193be3c87e89ffaa20e59a513a688221a`. Pengguna menyetujui subagen untuk semua peran dan satu commit setelah seluruh gate. Selama tahap pekerjaan, penanda no_changes pada bukti Git berarti tidak ada commit antara tahap. Perubahan lokal diperiksa terhadap sidik jari workflow.

Metadata Codex menunjukkan gpt-6.3-astra xhigh memeriksa rancangan secara baca saja. Leader gpt-6.3-astra menulis spesifikasi, memindahkan tiga driver tanpa perubahan isi, menyesuaikan konsumen, menambah diagnostik dan uji desktop serta menulis dokumentasi. Subagen gpt-6.2-sol medium membuat skrip pemisahan dalam tugas implementasi terkoordinasi. Penempatan ini mengikuti batas penulisan skill develop.

## Keputusan

Blood 0.0.23 menolak std.sys.Host di dependensi Git. Memindahkan program ke tools/probes mempertahankan nama program dan menempatkan pemasangan layanan pada pemanggil. Demo streamlyrtc.main membutuhkan Stdio. Mengisi cache setelah penguncian mengubah hash paket. Karena itu uji menyiapkan header, pustaka statis dan lisensi dalam snapshot Git lokal sebelum penguncian. Artefak tersebut hanya untuk uji sementara.

## Regresi

Di macOS arm64, blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test lulus 212/212. Kedua program streamlyrtc.desktop.main dan streamlyrtc.measure.main berhasil dibangun. scripts/session-test.sh sempat gagal 21/22 pada pemeriksaan bind sesudah penutupan di 0029. Tiga pengulangan tanpa perubahan lulus 22/22. Penyebab belum terkonfirmasi. scripts/video-test.sh lulus 28/28, scripts/package-test.sh lulus 201/201 dan konsumen eksternal, scripts/receiver-test.sh lulus dua proses. Lima kelompok transport_test.c lulus.

Uji Chromium 161 melalui node scripts/browser-ipv4.mjs lulus 38 skenario dan --host lulus dua skenario. tests/e2e/input-macos.sh dan desktop-macos.sh lulus termasuk jawaban asing, tawaran asing, versi pilihan salah serta pengujian kegagalan lama. Driver pengukuran saat ini berhasil membuat program dari revisi dasar. Setelah driver dipindah dari lokasi percobaan tests/probes ke tools/probes, pengembang kedua gpt-6.2-sol medium memeriksa kesamaan byte, build streamlyrtc.probe.main dan dua kasus Chromium Host. blood lint keluar 1 pada kedua revisi dengan 12 peringatan dan 19 saran yang sama.

## Uji pemisahan

Pada percobaan awal, tes mandiri sempat gagal 200/201 di 0009 lalu 200/201 di 0004 pada percobaan terpisah. Keduanya melaporkan DisconnectReason. Penyebab belum pasti. Subagen pertama dihentikan setelah tidak ada kemajuan. Leader menyelesaikan integrasi termasuk pembatasan akses baca melalui sandbox-exec dan pemeriksaan lock. Percobaan dua tata letak menemukan bahwa perbandingan sumber ikut menolak perubahan package.lock yang diperlukan. Sekarang skrip membandingkan lock kedua aplikasi pada entri RTC serta memeriksa keutuhan setiap lock selama build. Sumber diperiksa terpisah.

Pada pengulangan saat build lain berjalan, tes RTC mandiri 0005 juga mengembalikan DisconnectReason dan 200/201 lulus. Ketiga kasus memakai soket UDP loopback. Tidak ada bukti cukup untuk menyimpulkan penyebab yang sama. Tidak ada perubahan pada sumber protokol, tenggat atau tes RTC untuk mengatasi kegagalan ini.

## Bukti AC-1 sampai AC-4

Pengulangan terpisah tests/e2e/split-macos.sh memakai Blood 0.0.23 dan CMake 4.5.1 dari mise. OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0 lulus pemeriksaan arsip. RTC 201/201. Git tree `28b60a8d8bed0a8e34098684349a6db874bf76c2` sama untuk revisi lokal di akar `de5c11e3efa5cd5023158c445cd9cafe7bbc07ad` dan subdirektori `3e8d9b466e2227830f17cde7868c475f71f19db3`. Pembatasan baca berlaku pada proses penyiapan dan perintah Blood. Skrip pelaksana menyalin sumber saat mulai serta memeriksa entri UI dari lock workspace sebelum isolasi. Repositori sementara dihapus saat skrip berakhir.

Pada kedua tata letak, pemeriksaan izin FFI dan callback, lock dan identitas sumber lulus. Host 6/6 dan Viewer 11/11. Masing masing menampilkan pilihan 17 lalu 42 dengan ACK dan gambar sesuai. Viewer menolak jawaban asing. Host menolak tawaran asing dan versi pesan salah. Tidak ada penerapan atau konfirmasi pada kasus negatif. Proses berakhir dan port hasil negosiasi bisa diikat kembali. Exit 0. AC-5 sesudah pemisahan, blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test kembali lulus 212/212.

## Verifikasi sesudah review

[BUG-001](bugs/BUG-001.md) memperketat isolasi. Pengembang Sol membuktikan pembacaan penanda induk pada versi awal. Debugger Sol menambahkan pemeriksaan negatif dan Leader memindahkan log native ke TMPDIR paket. tests/e2e/split-macos.sh lulus dari awal dengan revisi lokal `38e77f1cb6c28dba3ae08c0866b8235b0c518966` dan `49cfc5ccd007d0d0fce5e93451b05a4c4a17b84f`. Tidak ada perubahan kode aplikasi atau protokol sesudah ulasan pertama.
