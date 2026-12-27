# Review, main, 2026-12-27

**Reviewed by**: GPT-6.2 Sol (high), subagent independen review-ice-1 (penulis GPT-6.3 Astra)
**Scope**: 10 berkas, main vs origin/main, `09f98d658a8bf7507d1e41e00438d1214974fb9a` hingga `ab4d68419249d1080ea2fc8a31621634209cb818`
**Verdict**: Changes requested

## Summary

Sesi IPv4 kini dapat memilih peer melalui permintaan masuk atau sukses pemeriksaan keluar, lalu mensyaratkan konfirmasi sebelum mengirim data aplikasi. Pemeriksaan sumber, umur, generasi dan pemakaian ulang transaksi mendukung AC-1, AC-2 dan AC-4. Pada AC-3, aplikasi yang mendeteksi kedaluwarsa lewat fungsi kirim bisa kehilangan peristiwa putus. Jadwal pembaruan pertama juga dapat terlalu cepat ketika balasan lama tiba setelah beberapa percobaan ulang.

## Major

### 🟠 Peristiwa putus hilang saat fungsi kirim menemukan izin kedaluwarsa, `session.blood:215`

**Problem**: Buat sesi dengan pengamat `.None` dan terima peristiwa melalui `poll` atau `poll_with`. Jika `send_text` atau `send_video` memanggil `ready` tepat pada tenggat sebelum `poll` berikutnya, `finish` menutup sesi dan hasil `Disconnected(.ConsentExpired)` dibuang. Pengiriman menghasilkan `.Closed`. Pemanggilan `poll` kemudian terhenti di `live` pada baris 382. Hal serupa terjadi ketika callback memanggil fungsi kirim pada batas waktu. Fase sudah `.Closed` saat pemeriksaan di baris 409.

**Why it matters**: AC-3 mewajibkan satu pemberitahuan putus. Aplikasi yang memakai API peristiwa seperti probe kehilangan alasan terminal walaupun antrean sudah dibersihkan. Tes `session_tests.blood:242` selalu mendahulukan `poll`.

**Suggested fix**: Simpan peristiwa terminal yang timbul dari jalur kirim untuk dikembalikan satu kali oleh pemilik I/O. Lepaskan sumber daya dan hentikan keluaran segera. Pastikan pengamat yang terpasang hanya menerima satu pemberitahuan. Uji kedaluwarsa dengan kiriman lebih dahulu, termasuk kiriman dari callback, lalu periksa satu `ConsentExpired`, penolakan berikutnya dan soket kosong.

### 🟠 Validasi baru pada atribut STUN belum diuji dengan paket bertanda tangan sah, `ice.blood:204`

**Problem**: Cabang baru pada baris 204–220 menolak prioritas nol, port hasil pemetaan nol, kolom cadangan kode galat, teks alasan UTF-8 rusak serta atribut permintaan pada respons. Kasus negatif di `ice_tests.blood:91` dan `ice_tests.blood:141` mengubah nama, asal, sandi, ID atau panjang. Paket itu gagal sebelum cabang baru tersebut. Balasan 403 yang diuji memiliki format yang benar.

**Why it matters**: Regresi yang menerima 403 rusak dapat memutus A atau menghapus B. Sukses dengan atribut cacat juga bisa memberi persetujuan atau menghabiskan transaksi yang sah. Kasus-kasus AC-2 sampai AC-4 yang ada tetap dapat lulus.

**Suggested fix**: Uji atribut cacat satu per satu dengan integritas dan fingerprint yang dihitung ulang. Periksa bahwa permintaan gagal memilih jalur dan bahwa respons gagal memperbarui atau mencabut izin. Susulkan respons sah dengan transaksi yang sama untuk membuktikan entri tetap tersedia.

## Minor

### 🟡 Balasan terlambat dapat membuat pemeriksaan berikutnya langsung jatuh tempo, `ice.blood:285`

**Problem**: Jadwal pertama memakai waktu kirim transaksi yang dijawab. Misalnya, pemeriksaan berangkat pada 1.000 ms dan berulang tiap 250 ms sampai 7.000 ms. Balasan pertama untuk transaksi 1.000 ms tiba pada 7.010 ms. Nilai `next_check` berada pada 5.000–7.000 ms. `session.blood:351` segera mengirim pemeriksaan tambahan hanya 10 ms sesudah kiriman terakhir.

**Why it matters**: Jeda pembaruan awal keluar dari rentang 4–6 detik yang diminta spesifikasi 0004. Tes `ice_tests.blood:304` menjawab permintaan pertama dalam 10 ms sehingga tidak menguji urutan ini.

**Suggested fix**: Gunakan waktu kirim terakhir yang berhasil ke tujuan terpilih untuk menghitung jadwal saat konfirmasi pertama. Pertahankan waktu transaksi yang dijawab untuk RTT dan waktu terima untuk tenggat izin. Uji respons lama yang masih berlaku sesudah beberapa percobaan ulang.

### 🟡 Statistik DTLS menyembunyikan jabat tangan yang selesai lebih dulu, `session.blood:156`

**Problem**: `secure` menetapkan `s.protected` pada baris 239 setelah identitas cocok. Jika balasan ICE masih tertahan, baris 354 mempertahankan fase `.Securing`. Rumus `connected && s.protected` membuat `dtls_connected` selalu mengikuti `connected` selama sesi hidup.

**Why it matters**: Pemanggil yang memeriksa penyebab sesi belum siap melihat DTLS belum selesai walaupun hanya menunggu persetujuan balik. Probe hanya memeriksa nilai DTLS setelah `Connected`.

**Suggested fix**: Hitung status DTLS dari proteksi yang sudah terpasang pada jalur hidup. Uji snapshot sesudah jabat tangan ketika konfirmasi masih tertahan, sesudah konfirmasi dan setelah tutup.

## Strengths

- Pencocokan IP, port, generasi dan ID terjadi sebelum transaksi dihabiskan. Penolakan 403 dari calon membatalkan transaksi calon tersebut dan mempertahankan jalur aktif.
- Batas transaksi, tes dua soket, jam uji selama 35 detik dan pengamatan datagram Chromium memeriksa perilaku dari beberapa sisi. Statistik publik dan diagnostik tambahan hanya memuat status dan waktu. Pertukaran SDP di probe tetap lewat pipa privat.

## Test coverage

Delapan tes Blood baru mencakup pemilihan dua arah, RTT, asal keliru, pengulangan, tekanan tabel transaksi, pencabutan dan jadwal saat calon berganti. Tes sesi yang sudah ada memeriksa antrean video pada batas waktu dan saat 403 diterima. Chromium menambahkan skenario pemilihan keluar, penolakan calon dan pengulangan transaksi. Pemeriksaan jalur pengiriman mencakup antrean video, DTLS dan SCTP yang tersedia pada sesi IPv4. Tinjauan ini memakai diff, kode lengkap dan bukti pengembangan yang tersedia. Celah pengujian ada pada empat temuan di atas.

---

# Review kedua, main, 2026-12-27

**Reviewed by**: GPT-6.2 Sol (high), subagent independen `review-ice-2` (penulis GPT-6.3 Astra)

**Scope**: 15 berkas, `main` terhadap `origin/main`, `09f98d658a8bf7507d1e41e00438d1214974fb9a` hingga `faf27f496a468e0766413a1f73b0f832458fcb55`. Perbaikan ditinjau juga sejak `161fc27`.

**Verdict**: Approve with nits

## Summary

Putusan terbaru menyetujui integrasi 0004 dengan satu catatan kecil tentang jeda pemeriksaan calon. Keempat temuan awal selesai. Pemilihan tanpa nominasi, pencocokan transaksi, penghentian kiriman dan pemisahan penolakan calon memenuhi AC-1 sampai AC-4.

## Hasil pemeriksaan ulang

* [BUG-001](bugs/BUG-001.md) selesai. `ready` melepas transport dan menyimpan satu peristiwa. `poll` mengambilnya sekali dan `poll_with` meneruskannya saat callback pertama selesai. Pengamat menerima pemberitahuan dari `finish` satu kali. Lihat `session.blood:215`, `session.blood:388`, `session.blood:418` dan `ice_tests.blood:343`.
* [BUG-002](bugs/BUG-002.md) selesai. Tes di `ice_tests.blood:458` menghitung ulang integritas dan fingerprint setelah mengubah atribut. Permintaan cacat gagal memilih jalur. Balasan sah pada transaksi yang sama masih memberi RTT 12 ms setelah empat respons cacat.
* [BUG-003](bugs/BUG-003.md) selesai. `ice.blood:125` mencatat kiriman yang berhasil per tujuan. Pada `ice.blood:282` dan `ice.blood:294`, jawaban untuk kiriman pertama memakai waktu usaha terakhir untuk jadwal. Tes di `ice_tests.blood:400` memeriksa kedua arah pemilihan, RTT 6.010 ms dan tenggat 37.010 ms.
* [BUG-004](bugs/BUG-004.md) selesai berdasarkan [kontrak publikasi 0023](../../specs/0023-statistik-sesi-untuk-aplikasi.md#L47). Saran awal untuk menerbitkan DTLS lebih dini gugur. `session.blood:158` dan `ice_tests.blood:434` sesuai dengan waktu publikasi yang disyaratkan.

## Minor

### 🟡 Calon lain masih memakai satu jeda 50 ms setelah jalur terpilih, `ice.blood:160`

**Problem**: Misalnya A dan B diperiksa pada 1.000 ms. Baris 141 menjadwalkan keduanya pada 1.050 ms. Jika A menjawab pada 1.012 ms, `select_initial` menghapus transaksi lama dan memilih A. Nilai `next_candidates` masih 1.050 ms. Pada waktu itu `reverse_check` memeriksa B lagi, hanya 50 ms setelah kiriman terakhir.

**Why it matters**: [Spesifikasi 0004](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md#L54) menetapkan jeda 250 ms bagi calon sesudah ICE terpilih. Setiap calon yang tersisa bisa menerima satu pemeriksaan terlalu dini. Jadwal pemeriksaan aktif A tetap berjalan mandiri.

**Suggested fix**: Saat jalur terpilih, Anda bisa menjadwalkan ulang pemeriksaan calon yang tersisa berdasarkan waktu putaran sebelumnya dan jeda 250 ms. Uji dua tujuan pada jam di atas. Pastikan B baru diperiksa kembali pada 1.250 ms dan jadwal persetujuan A tetap mengikuti kiriman terakhir ke A.

## Strengths

* Pemeriksaan alamat, generasi, ID, umur dan integritas mendahului pemakaian transaksi. Tabel yang penuh tetap melindungi pemeriksaan tujuan aktif.
* Pemisahan waktu kirim, waktu percobaan terakhir dan waktu balasan menjaga RTT serta tenggat izin saat respons datang terlambat.

## Test coverage

Tinjauan ini menelusuri kedua diff, kode lengkap dan bukti [pengujian terintegrasi](development-report.md#perbaikan-setelah-ulasan-pertama). Laporan mencatat 48 tes Blood lulus di tiap mode serta 22 skenario Chromium lulus pada sumber `71968ed`. Tes di `ice_tests.blood:118` memeriksa jeda 50 ms sebelum pemilihan dengan satu calon. Tes di `ice_tests.blood:214` memeriksa jeda 250 ms saat jalur sudah aktif. Kombinasi dua calon yang sudah diperiksa sebelum pemilihan masih perlu dicakup untuk mengunci waktu peralihan.

---

# Review ketiga, main, 2026-12-27

**Reviewed by**: GPT-6.2 Sol (high), subagent independen `review-ice-3` (penulis GPT-6.3 Astra)

**Scope**: 16 berkas, `main` terhadap `origin/main`, `09f98d658a8bf7507d1e41e00438d1214974fb9a` hingga `b8ea2f0f1a9c9cf47086ca5ab167064a943efefe`. Fokus pada perubahan sejak `ccc99b8`.

**Verdict**: Approve

## Summary

[BUG-005](bugs/BUG-005.md) selesai. Setelah A terpilih, sesi menghitung jadwal B dengan jeda 250 ms sejak putaran terakhir. Pemeriksaan aktif A tetap mengikuti tenggatnya sendiri. Kelima temuan ulasan sebelumnya selesai dan integrasi 0004 memenuhi AC-1 sampai AC-4.

## Strengths

* [Perhitungan jadwal](../../../ice.blood#L72) memakai waktu putaran terakhir dan status jalur saat ini. `ice_wait` dan `reverse_check` memakai fungsi yang sama sehingga waktu bangun dan pengiriman sesuai saat jalur berubah.
* [Tes dua tujuan](../../../ice_tests.blood#L501) memilih A melalui permintaan masuk dan balasan pemeriksaan keluar. Tes memeriksa langsung datagram yang diterima B dan memastikan alamat serta tenggat A tetap sama.

## Test coverage

Pada jam uji, A dan B menerima pemeriksaan pada 1.000 ms. A terpilih pada 1.012 ms. Dengan batas tunggu 25 ms, `ice_wait` mengembalikan 25 ms pada 1.049 ms dan 10 ms pada 1.240 ms. Soket B tetap kosong setelah pemeriksaan pada 1.050 dan 1.249 ms. B menerima ID transaksi baru pada 1.250 ms.

Saya menelusuri perubahan dan [bukti verifikasi pengembang](development-report.md#verifikasi-revisi-3807aa5). Tes BUG-005 gagal pada kode lama dan lulus setelah perbaikan. Laporan mencatat 49 tes Blood lulus di tiap mode tanpa cache dan 22 skenario Chromium lulus pada revisi `3807aa5`.

---

# Review keempat, main, 2026-12-27

**Reviewed by**: GPT-6.2 Sol (high), subagent independen `review_docs` (penulis GPT-6.3 Astra)

**Scope**: 4 berkas, `main` terhadap revisi dasar `3a552387ffa364bf464a454b0e364d6c733ee629` hingga `c89dca0fc3428bc35afae5beff5cb4bf391b10bb`. Ulasan mencakup scope 0004, spesifikasi 0004 dan kedua indeks.

**Verdict**: Approve

## Summary

Status `done` pada [scope 0004](../0004-pemilihan-peer-dan-persetujuan-ice.md) dan `Accepted` pada [spesifikasi 0004](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md) sesuai dengan tujuh kotak yang dicentang dan bukti untuk AC-1 sampai AC-4. Saya mencocokkan judul dan status tiap berkas dengan kedua indeks. Dari 26 scope, satu demo berstatus `existing`, tiga fitur berstatus `done` dan 22 berstatus `in-progress`. Dari 25 spesifikasi, 0002 sampai 0004 berstatus `Accepted` dan 0005 sampai 0026 berstatus `Proposed`.

## Strengths

* Seluruh 118 tautan lokal pada empat dokumen memiliki tujuan yang tersedia. Scope 0004 menghubungkan pembaca langsung ke [verifikasi](development-report.md), ulasan dan [hasil uji](test-report.md).
* [Indeks spesifikasi](../../specs/index.md#operasi-publik) mencatat status ICE, izin dan RTT STUN sejak 0004 sesuai dengan [SessionStats](../../../session.blood#L135). Kontrak statistik lengkap tetap terdaftar pada 0023.

## Test coverage

Saya mencocokkan status dengan persetujuan ulasan ketiga pada `b8ea2f0` dan [hasil pengujian](test-report.md) pada `3e16a11`. Laporan mencatat 49 tes Blood lulus di tiap mode, termasuk 14 tes khusus 0004, serta 22 skenario Chromium lulus. Pemeriksaan tautan, jumlah status dan `git diff --check` lulus pada revisi dokumentasi ini.
