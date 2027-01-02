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

**Problem**: Ketika `Rtc.recv` sudah mengembalikan nilai negatif, pemilik masih membaca jam dan memeriksa `deadlines` sebelum memproses `Io`. Bila thread lain menjalankan `streamly_rtc_close_wait` pada sela itu, `native/transport.c:86` menandai sesi berhenti. Baris 277 menghasilkan `LocalClose`, sehingga baris 411 terlewati. Bahkan sesudah propagasi galat, `request_close` di baris 211–212 menetapkan `LocalClose` jika thread lain sudah mengubah tanda berhenti. Uji `scripts/session-test.sh:204` baru memulai dua thread setelah callback `Disconnected` memperoleh alasan akhir.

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

## Tinjauan ulang independen pada `fd6aa77`

**Reviewed by**: Codex, subagent `review6b` (penulis kode dan tes `gpt-6.3-astra`)

**Scope**: 17 berkas pada `main`, dari `6498612` sampai `fd6aa77`, termasuk perbaikan setelah `638bdcf`.

**Verdict**: Changes requested

### Summary

Ketiga temuan awal sudah ditangani. Perbaikan urutan galat I/O memperkenalkan regresi pada pemilihan jalur ICE. Kegagalan mengirim ke satu calon kini dapat memutus sesi yang jalur aktifnya masih sehat.

### Major

#### 🟠 Kegagalan kirim ke calon ICE menutup seluruh sesi, `native/transport.c:214`

**Problem**: `streamly_rtc_send` memanggil `io_failure` untuk setiap kegagalan permanen `sendto`. Fungsi itu langsung mencatat `STOP_IO` di baris 86. Jika pemeriksaan calon B menghasilkan `ENETUNREACH`, `ice.blood:125` sampai baris 128 mengabaikan galat sesuai kontrak calon. Namun tanda berhenti sudah aktif. Pengiriman ke A ikut ditolak di `native/transport.c:208` dan `dispatch` menyelesaikan sesi dengan `Disconnected(Io)` di `session.blood:492`. Balasan ke alamat alternatif di `ice.blood:249` mengalami masalah serupa.

**Why it matters**: Satu alamat tanpa rute dalam tawaran dengan beberapa kandidat dapat menggagalkan pemilihan jalur lain atau memutus panggilan yang sudah terhubung. Sebelum perubahan ini, pemeriksaan calon yang gagal tetap mengizinkan penggunaan jalur aktif.

**Suggested fix**: Beri penyedia informasi apakah kegagalan kirim pada tujuan itu fatal bagi sesi. Pertahankan pencatatan atomik untuk jalur aktif. Tambahkan simulasi `sendto` yang gagal hanya untuk calon B. Periksa bahwa A tetap menerima paket, sesi tetap berjalan dan galat permanen berikutnya pada A menghasilkan tepat satu `Disconnected(Io)`.

### Strengths

* Pemilik melepaskan transport sesudah callback terminal selesai. Penunggu memeriksa token kembali setelah bangun sehingga handle lama aman dipakai ulang.
* Kedua API polling kini mengambil alasan tertunda dari satu tempat. Pengambilan mengosongkan slot sebelum handler dipanggil.

### Test coverage

Tinjauan statis mencakup AC-1 sampai AC-4, diff lengkap dan [hasil verifikasi pengembang](development-report.md). `git diff --check` lulus. Saya menelusuri BUG-001 di `session_tests.blood` dan kedua urutan BUG-002 serta urutan observer BUG-003 di `scripts/session-test.sh`. Tes tersebut memeriksa pengambilan satu alasan setelah dua kali tutup, persaingan dua penutup dengan galat baca, dan pembatalan handler biasa sesudah observer meminta tutup. Tes kandidat yang ada memakai alamat loopback yang dapat dijangkau. Reproduksi kegagalan kirim di atas berasal dari penelusuran kode.

## Tinjauan ulang independen pada `4c698d4`

**Reviewed by**: Codex, subagent `review6c` (penulis kode dan tes `gpt-6.3-astra`)

**Scope**: 19 berkas pada `main` dari `6498612` sampai `4c698d4`, termasuk perbaikan setelah `fd6aa77`.

**Verdict**: Approve

### Summary

BUG-004 sudah diperbaiki. Kegagalan pemeriksaan kandidat dan balasan ke alamat alternatif mempertahankan sesi aktif. Kegagalan permanen pada jalur aktif menghasilkan satu `Disconnected(Io)`. Tinjauan AC-1 hingga AC-4 menghasilkan nol temuan pada semua tingkat keparahan.

### Strengths

* `ice.blood:132` dan `ice.blood:258` menggunakan `send_candidate` untuk kedua kiriman alternatif. Di `native/transport.c:202`, kedua jalur memeriksa status tutup di bawah kunci yang sama. Hanya kegagalan permanen jalur aktif yang mencatat alasan I/O.
* `session.blood:474` mengambil satu alasan tertunda sebelum memanggil handler. Pemeriksaan terpisah sebelum setiap callback di `session.blood:219` menghormati permintaan tutup dari observer.

### Test coverage

Saya menjalankan `blood test -k '0006'` tanpa cache hasil (3/3), `scripts/session-test.sh` (8/8) dan `git diff --check` untuk seluruh rentang (lulus). Uji BUG-004 menolak dua kiriman ke port alternatif, lalu memastikan peer aktif menerima paket. Saat port aktif ikut ditolak, satu peristiwa putus diikuti hasil `Closed`. BUG-001 hingga BUG-003 juga lulus, mencakup dua kali tutup sebelum `poll_with`, dua urutan galat baca dan penutupan, serta urutan tiga callback.

Untuk AC-1 dan AC-4, uji penyedia memeriksa percobaan ulang pada port yang sama, pelepasan saat aktivasi gagal, dua penunggu dan bind ulang. Untuk AC-2 dan AC-3, saya juga meninjau pemicu penutupan di `probe.blood` dan [hasil Chromium dari pengembang](development-report.md).

* [x] Tinjauan independen atas 4c698d4 selesai.
