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
