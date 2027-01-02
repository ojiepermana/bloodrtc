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

Saya membangun `blood build streamlyrtc.probe.main -o <direktori sementara>/probe` dan memberi masukan sintetis melalui pipa lokal berdasarkan fixture video di `session_tests.blood:46`. Pemeriksaan berakhir saat probe menerbitkan jawaban atau menolak tawaran. Bukti konflik berasal dari kolom media pada jawaban. Saya tidak mencatat SDP lengkap atau kredensial. Saya menjalankan `blood check` dan `blood test`. Keduanya lulus dengan 23 tes dijalankan dan enam hasil dari cache. Bukti 19 skenario Chromium berasal dari [laporan pengembangan](development-report.md). Percobaan tambahan ini hanya menguji negosiasi awal.

## Tinjauan ulang main, 2026-12-27

**Peninjau** GPT-6.2 Sol (high), penulis GPT-6.3 Astra

**Cakupan** 17 berkas pada `main` terhadap `origin/main`, dari `aefa3d8` hingga `8ca7e2d`, dengan fokus perbaikan sejak `25b8bac`.

**Putusan** Approve with nits

### Ringkasan

Kedua temuan Major sudah diperbaiki dan kekurangan cakupan kandidat sudah ditutup. Jawaban menjaga posisi bagian yang ditolak (AC-1), urutan grup (AC-2), pemetaan media terpilih (AC-3) dan kesempatan mengulang setelah gagal (AC-4). Ada satu kasus tepi baru saat nomor PT yang sama ditulis dalam dua bentuk.

### Hasil pemeriksaan temuan awal

* [BUG-001](bugs/BUG-001.md) selesai. Probe menolak slot audio dengan port nol dan menyisakan grup `v d` saat Opus berbenturan dengan H.264 96 atau RTX 111. Ketika Opus 113 juga ditawarkan, probe memilih 113 dan grup kembali berisi `v d a`.
* [BUG-002](bugs/BUG-002.md) selesai. Probe menolak ID 3 dengan dua URI pada video dan audio aktif. ID audio 4 diterima, sedangkan video hanya memuat ID 3 untuk playout delay. Ketika audio ditolak, konflik dari bagian itu diabaikan. Uji regresi memastikan fase tetap `Bound` dan percobaan ulang berhasil pada sesi yang sama.
* [BUG-003](bugs/BUG-003.md) selesai. Uji di `sdp_tests.blood:289` membandingkan panjang dan setiap isi daftar internal dengan 16 tujuan UDP unik pertama. Kandidat dari bagian yang ditolak, TCP, port nol, duplikat IPv4 terpetakan dan tujuan unik ke-17 tersaring.

### Minor

#### 🟡 Dua penulisan PT lolos sebagai pemetaan berbeda, `sdp_media.blood:190` dan `sdp_media.blood:194`

**Masalah** Probe menolak dua baris `rtpmap` yang memetakan 111 ke PCMU dan Opus. Ketika nomor pada baris Opus ditulis `0111`, probe menerima Opus 111. `audio_choice` membaca angka desimal lalu mengabaikan hasil pencarian atribut yang memakai awalan teks `111 `.

**Dampak** Tawaran dengan ejaan angka yang berbeda dapat menetapkan dua codec pada PT yang sama dalam satu bagian audio. Jawaban dapat memakai codec yang berbeda dari pemetaan yang dibaca peer (AC-3).

**Saran perbaikan** Samakan pembacaan PT pada daftar format dan atribut codec. Bandingkan semua pemetaan nomor yang sama sebelum memilih Opus. Uji konflik `111` dan `0111`, lalu ulangi dengan satu pemetaan sah pada sesi yang sama.

### Kekuatan

* Pemilihan ulang Opus memeriksa PT video utama dan RTX sebelum membaca parameter stereo.
* Validasi ekstensi audio berbagi tabel ID dengan video tanpa mengaktifkan ekstensi video dari atribut audio.

### Cakupan pengujian

Saya membaca kedua diff, 17 berkas perubahan, scope dan spesifikasi terkait. `git diff origin/main...main --check` lulus. `git status --short` dan `git ls-files --others --exclude-standard` kosong sebelum penulisan laporan. `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0003 AC-'` (16 dari 16 lulus) dan `node --check scripts/browser-ipv4.mjs` berhasil.

Saya membangun `blood build streamlyrtc.probe.main -o <direktori sementara>/probe` lalu memeriksa hasil negosiasi awal melalui pipa lokal dengan variasi fixture `bundled_offer`. Bukti paket RTP pertama dan penerimaan jawaban oleh Chromium mengacu pada [laporan pengembangan](development-report.md). Tester menjalankan ulang seluruh skenario browser secara terpisah.

## Tinjauan ketiga main, 2026-12-27

**Peninjau** GPT-6.2 Sol (high), penulis GPT-6.3 Astra

**Cakupan** 18 berkas pada `main` terhadap `origin/main`, dari `aefa3d8` hingga `4526a85`, dengan fokus pada `2e1d6f3..4526a85`.

**Putusan** Approve

### Ringkasan

[BUG-004](bugs/BUG-004.md) selesai. Parser menyamakan nomor PT sebelum memeriksa konflik codec. Dua pemetaan berbeda untuk satu PT menghasilkan `InvalidOffer` dan tawaran sah berikutnya berhasil pada sesi yang sama. Revisi terpadu memenuhi AC-1 hingga AC-4 tanpa temuan baru.

### Kekuatan

* Dua uji regresi memeriksa konflik audio dan video, pemulihan dari tahap `Bound` serta penulisan PT yang konsisten pada jawaban RTX dan umpan balik NACK.

### Cakupan pengujian

`git diff origin/main...HEAD --check` dan `node --check scripts/browser-ipv4.mjs` lulus. `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0003 AC-'` menjalankan 18 tes dan semuanya lulus. Bukti tiga skenario Chromium pada revisi ini mengacu pada [laporan pengembangan](development-report.md). Tester menangani pengulangan seluruh skenario browser.

## Tinjauan penerimaan 0003, 2026-12-27

**Peninjau** GPT-6.2 Sol (high), penulis GPT-6.3 Astra

**Cakupan** Empat berkas dokumentasi pada `main`, `0a8c8d4..f578b65`.

**Putusan** Approve with nits

### Ringkasan

Status `done` dan `Accepted` sesuai dengan persetujuan pengguna serta bukti AC-1 hingga AC-4. Indeks spesifikasi mencatat dua spesifikasi diterima dan 23 usulan. Semua tautan lokal pada empat berkas dapat dibuka.

### Minor

#### 🟡 Jumlah fitur selesai di ringkasan sesi, `docs/scope/index.md:60`

**Masalah** Ringkasan 0001 sampai 0006 masih menghitung satu fitur selesai, sedangkan tabel mencatat 0002 dan 0003 selesai.

**Dampak** Pembaca ringkasan menghitung satu fitur terlalu banyak dalam pengerjaan.

**Saran perbaikan** Sesuaikan jumlah menjadi `1 existing, 2 done, 3 in-progress`.

### Kekuatan dan cakupan pengujian

Tautan langsung ke [hasil uji](test-report.md) memudahkan pemeriksaan urutan BUNDLE dan header RTP pertama. Laporan mencatat 35 tes lulus per mode Blood dan 19 skenario Chromium lulus. Sumber Blood, kode native, skrip dan konfigurasi pengujian sama dengan revisi yang disetujui pada `4526a85`.

## Tindak lanjut penerimaan 0003, 2026-12-27

**Putusan Sol** Approve. Temuan minor ditutup. Perubahan satu baris pada `5f229ed..7c0cfa1` menyelaraskan [ringkasan sesi dan transport](../index.md#ringkasan-per-area) dengan tabel. Status 0001 adalah `existing`, 0002 dan 0003 `done`, serta 0004–0006 `in-progress`. Sumber Blood, kode native, skrip dan konfigurasi pengujian tetap sama dengan `4526a85`.
