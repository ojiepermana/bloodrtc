# Review, main, 2026-12-27

**Reviewed by**: Codex, subagent independen `review6` (penulis kode dan tes `gpt-6.3-astra`)

**Scope**: 13 berkas, `main` dari `6498612c7c8eb7c4b7548c349e70436a086e7afc` sampai `638bdcffff499b4b8e2637585ec2b67c94665398`

**Verdict**: Changes requested

## Summary

Aktivasi sesudah penyusunan SDP dan pelepasan oleh satu pemilik mendukung AC-1 dan AC-4. Dua jalur masih dapat menghilangkan informasi terminal yang diwajibkan AC-2. Pemilik yang memakai `poll_with` kehilangan peristiwa setelah kegagalan kirim di luar callback. Penutupan dari luar juga bisa mengganti kegagalan I/O yang sudah terjadi.

## Major

### 🟠 `poll_with` melewatkan putus setelah kegagalan kirim, `session.blood:507`

**Problem**: Gunakan sesi tanpa observer dari `ice_tests.blood:343`. Setelah tenggat habis, `send_text` menghasilkan `Closed` dan `send_failed` menyimpan `Disconnected(ConsentExpired)` di `pending_disconnect` pada baris 294. Ganti `poll` di baris 365 tes dengan `poll_with` yang menghitung peristiwa. `dispatch` menolak fase `Closed` di baris 469 sebelum callback menerima alasan tersebut. Pada `6498612`, `poll_with` mengambil peristiwa lewat `poll`. Sekarang hanya `poll` yang mengambilnya di baris 489. Pemanggilan ulang `close` di baris 267 juga menghapus alasan yang masih tertunda.

**Why it matters**: Aplikasi yang mengirim di antara dua panggilan `poll_with` dapat kehilangan satu-satunya pemberitahuan terminal. Pemilik juga kehilangan alasan awal jika mengulangi `close` sebelum membaca hasil kirim yang fatal.

**Suggested fix**: Satukan pengambilan peristiwa tertunda untuk kedua API. Pastikan hanya satu pemanggil yang mengambilnya, pertahankan alasan saat `close` diulang, dan hindari akses transport yang sudah dilepas. Uji `send_text` di luar callback lalu `poll_with`, periksa satu `ConsentExpired`, lalu pastikan kedua API memberi `Closed` pada langkah berikutnya. Pertahankan jaminan umur callback AC-4 saat menyusun urutan pelepasan.

### 🟠 Permintaan tutup dapat menimpa kegagalan I/O lebih awal, `session.blood:410`

**Problem**: Ketika `Rtc.recv` sudah mengembalikan nilai negatif, pemilik masih membaca jam dan memeriksa `deadlines` sebelum memproses `Io`. Bila thread lain menjalankan `brtc_close_wait` pada sela itu, `native/transport.c:86` menandai sesi berhenti. Baris 277 menghasilkan `LocalClose`, sehingga baris 411 terlewati. Bahkan sesudah propagasi galat, `request_close` di baris 211–212 menetapkan `LocalClose` jika thread lain sudah mengubah tanda berhenti. Uji `scripts/session-test.sh:204` baru memulai dua thread setelah callback `Disconnected` memperoleh alasan akhir.

**Why it matters**: Pemanggil melihat penutupan lokal meski I/O lebih dulu gagal. Aplikasi kehilangan sebab pertama yang diperlukan untuk membedakan kegagalan transport dari penutupan biasa.

**Suggested fix**: Catat penyebab pertama pada saat penyedia mendeteksi kegagalan permanen dan gunakan satu transisi bersama untuk mengurutkannya dengan permintaan lokal. Pertahankan penyebab itu sampai pemberitahuan terakhir. Untuk menguji urutannya, tahan pembacaan jam pertama setelah `recv` mengembalikan galat simulasi 4, jalankan dua penutup sampai keduanya menunggu, lalu lanjutkan pemilik. Periksa satu `Disconnected(Io)`. Balik urutan dengan meminta tutup sebelum galat dan periksa `LocalClose`.

## Minor

### 🟡 Jalur observer pada sesi aktif belum diuji, `session.blood:218`

**Problem**: Satu-satunya observer terpasang di `scripts/session-test.sh:110,123,137` memeriksa keheningan sebelum aktivasi. Seluruh skenario aktif memakai `.None`. Cabang masuk dan keluar observer serta pemeriksaan ulang sebelum `handle` di baris 225 belum diuji bersama.

**Why it matters**: Kesalahan yang meneruskan peristiwa biasa ke handler sesudah observer meminta tutup, atau yang menggandakan peristiwa terminal pada salah satu penerima, dapat lolos dari tes AC-2 dan AC-3.

**Suggested fix**: Pasang observer bersama `poll_with` dan catat urutan keduanya. Minta tutup melalui handle dari observer target awal, periksa hasil `Deferred`, pembatalan peristiwa biasa berikutnya dan tepat satu pemberitahuan terminal per penerima.

## Strengths

- Registri menelusuri ulang token saat penunggu bangun. Uji handle lama memeriksa bahwa sesi pengganti tetap berjalan.
- Uji bind ulang memeriksa port asli selama proses masih hidup. Uji dua penunggu memeriksa port masih terikat selama callback terminal berjalan.

## Test coverage

Tinjauan statis mencakup diff, 13 berkas, [spesifikasi 0006](../../specs/0006-penutupan-dan-kegagalan-sesi.md), tes kedaluwarsa 0004 dan [hasil eksekusi pengembang](development-report.md). Skenario reproduksi di atas berasal dari penelusuran kode. Pengembang mencatat 62 tes Blood, lima tes penyedia sementara dalam dua mode dan enam skenario Chromium. Cakupan meliputi koreksi SDP, kegagalan aktivasi, penutupan dari callback, token lama, antrean serta bind ulang. Dua jalur regresi AC-2 dan urutan observer memerlukan pemeriksaan tambahan.
