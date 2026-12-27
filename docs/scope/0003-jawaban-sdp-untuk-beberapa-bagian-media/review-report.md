# Tinjauan main, 2026-12-27

**Peninjau** GPT-6.2 Sol (high), penulis GPT-6.3 Astra

**Cakupan** 13 berkas pada `main` terhadap `origin/main`, dari `aefa3d8` sampai `2bace1e`, AC-1 hingga AC-4 spesifikasi 0003

**Putusan** Changes requested

## Ringkasan

Jawaban mempertahankan posisi media dan mengikuti urutan MID saat menempatkan kandidat. Probe menerima dua jenis konflik pada transport BUNDLE yang sama. Satu nomor muatan dapat menunjuk dua codec berbeda dan satu ID ekstensi dapat memiliki dua arti di media yang diterima.

## Major

### 🟠 Video dan Opus memakai PT yang sama pada satu transport, `sdp.blood:183`

**Masalah** Pemilihan Opus langsung memasukkan audio ke grup tanpa membandingkan PT dengan video utama dan RTX. Pada tawaran sintetis `BUNDLE v a`, probe menghasilkan `a=rtpmap:96 H264/90000` dan `a=rtpmap:96 opus/48000/2` pada port yang sama. Percobaan kedua memasangkan RTX 111 dengan video 96 dan menghasilkan Opus 111 pada grup itu juga.

**Dampak** Jawaban menetapkan dua arti untuk satu PT. Penerima yang memeriksa pemetaan codec BUNDLE dapat menolak jawaban sebelum video tampil. Aturan penggunaan ulang PT mengharuskan konfigurasi codec yang sama pada satu grup. [RFC 9143 bagian 9.1.1](https://www.rfc-editor.org/rfc/rfc9143.html#section-9.1.1)

**Saran perbaikan** Periksa PT antarbagian RTP yang akan diterima sebelum menerbitkan hasil. Hindari benturan dengan PT utama dan RTX. Bila tidak ada pilihan Opus yang kompatibel, pertahankan slot audio dengan port nol dan keluarkan MID audio dari grup. Tambahkan uji kedua benturan dan pastikan PT video tetap sesuai dengan jawaban (AC-1 sampai AC-3).

### 🟠 Konflik ID ekstensi pada anggota BUNDLE lolos validasi, `sdp_media.blood:164`

**Masalah** Pemeriksaan di `sdp_media.blood:135` hanya melihat tabel ID milik sesi dan video. Pada video dengan `extmap:3` untuk playout delay dan Opus yang diterima dengan ID 3 untuk TWCC, probe mengembalikan jawaban sukses berisi kedua MID. Ketika kedua atribut dipasang di video yang sama, probe mengembalikan `InvalidOffer`.

**Dampak** AC-3 mensyaratkan penolakan dua arti untuk ID yang sama. Pemetaan itu berlaku untuk seluruh grup. Setelah sesi beralih ke `Checking`, pemanggil kehilangan kesempatan memperbaiki tawaran pada port yang sama sesuai AC-4. [RFC 9143 bagian 12](https://www.rfc-editor.org/rfc/rfc9143.html#section-12)

**Saran perbaikan** Validasi ID terhadap URI pada semua bagian RTP yang diterima bersama. Pertahankan pemilihan ID untuk paket video sesuai arah dan atribut video. Periksa konflik antara audio dan video, lalu ulangi dengan pemetaan sah pada sesi yang masih `Bound`. Pastikan bagian yang ditolak tetap diabaikan.

## Minor

### 🟡 Daftar kandidat remote belum diuji, `sdp.blood:210`

**Masalah** Tes di `sdp_tests.blood:23` menghitung kandidat lokal dalam jawaban. Kode baru di `sdp.blood:255` menyaring dan menyimpan kandidat remote. Jalur ICE saat ini memakai alamat dari pemeriksaan masuk sehingga tes browser tetap dapat lulus bila hasil penyaringan kosong.

**Dampak** Batas 16 tujuan, pembuangan duplikat dan pengabaian bagian yang ditolak pada langkah ketiga spesifikasi 0003 dapat berubah tanpa terlihat pada pengujian saat ini.

**Saran perbaikan** Uji isi daftar dengan 17 tujuan sah, satu duplikat IPv4 terpetakan, kandidat TCP, port nol dan kandidat pada bagian yang ditolak. Periksa 16 tujuan unik yang tersimpan.

## Kekuatan

* Pemilihan pemilik kandidat mengikuti urutan MID secara terpisah dari urutan serialisasi media. Uji Chromium memeriksa pemilik dan paket pertama.
* `sdp.blood:262` menyelesaikan serialisasi sebelum mengubah sesi. Uji kegagalan serialisasi memeriksa percobaan ulang pada sesi yang sama.

## Cakupan pengujian

Saya memeriksa `git diff origin/main...main`, `git diff origin/main...main --check`, `git status --short` dan `git ls-files --others --exclude-standard`. Pohon kerja bersih saat tinjauan dimulai. Saya membaca 13 berkas perubahan, tes terkait, spesifikasi 0003 dan laporan verifikasi.

Saya membangun `blood build bloodrtc.probe.main -o <direktori sementara>/probe` dan memberi masukan sintetis melalui pipa lokal berdasarkan fixture video di `session_tests.blood:46`. Pemeriksaan berakhir saat probe menerbitkan jawaban atau menolak tawaran. Bukti konflik berasal dari kolom media pada jawaban. Saya tidak mencatat SDP lengkap atau kredensial. Saya menjalankan `blood check` dan `blood test`. Keduanya lulus dengan 23 tes dijalankan dan enam hasil dari cache. Bukti 19 skenario Chromium berasal dari [laporan pengembangan](development-report.md). Percobaan tambahan ini hanya menguji negosiasi awal.
