# 0006 · Hasil uji penutupan dan kegagalan sesi

**PASS untuk AC-1 sampai AC-4 dan empat regresi pada 27 Desember 2026 (UTC).** Pada tiap mode, 63 tes Blood, delapan tes dengan simulasi kegagalan dan 30 skenario Chromium lulus. Lima kelompok uji C juga lulus. Seluruh proses selesai dengan kode 0.

## Revisi dan lingkungan

Penguji independen `test6` menjalankan rangkaian yang tersedia pada `main` di `bffd5008cf3f9dc7c5d318e6c8237b0f484ea868`. Direktori kerja bersih saat mulai. Selisih dari `6498612` mencakup 10 komit dan 19 berkas. Hanya [laporan tinjauan](review-report.md) yang berubah sejak persetujuan kode pada `4c698d4`.

Lingkungan uji memakai macOS 27.3.1 arm64, Apple Clang 21.0.0, Blood 0.0.23, Node.js 26.15.1 dan Chromium 161.0.8219.4. Kedua proses Chromium berjalan bersamaan dengan program probe terpisah. Cakupan jaringan terbatas pada IPv4 loopback dan alamat LAN di komputer yang sama. Skrip sesi menyimulasikan gangguan penyedia di salinan sementara dan memakai dua thread nyata untuk menguji penutupan serentak.

## Eksekusi dari akar paket

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Ketiga panduan tersedia | 0 masing-masing |
| `git diff --check 6498612 HEAD` | Lulus | 0 |
| `blood check`, `blood lint` | Paket valid, 0 temuan lint | 0 masing-masing |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 63/63 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 63/63 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0006` | 3/3 lulus, bagian dari 63 tes | 0 |
| `./scripts/session-test.sh` | 8/8 lulus | 0 |
| `./scripts/session-test.sh --release --engine native` | 8/8 lulus | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi lulus | 0 |
| `.blood/transport_test` | 5/5 kelompok lulus | 0 |
| `node scripts/browser-ipv4.mjs` | 30/30 lulus, ID `a39debe6-4b6b-4021-8c8c-15d977311491` | 0 |
| `node scripts/browser-ipv4.mjs --release` | 30/30 lulus, ID `1da85d59-23b6-4359-a340-6a1aaf3ceac0` | 0 |

Blood memakai penyimpanan pengguna dan memberi peringatan bahwa direktori lokal `.blood` diabaikan untuk penyimpanan ruang kerja. Semua eksekusi Blood mencatat 0 gagal, 0 dilewati dan 0 ditolak. Kedua mode Chromium menjalankan seluruh skenario.

## Bukti untuk [spesifikasi 0006](../../specs/0006-penutupan-dan-kegagalan-sesi.md)

| Kriteria | Pengamatan |
| --- | --- |
| AC-1 · PASS | Kegagalan identitas setelah bind, persiapan peran dan aktivasi I/O membebaskan port tanpa callback. Dua kegagalan aktivasi menutup sesi tanpa menerbitkan SDP. Setelah tawaran ditolak atau terjadi `AnswerFailed`, sesi tetap `Bound`. Percobaan berikutnya berhasil di port yang sama. |
| AC-2 · PASS | Setelah percobaan ulang, sesi menghasilkan satu `Connected` dan satu `Disconnected(PeerClosed)` saat peer menutup DTLS. Penutupan saat `Checking` serta kegagalan identitas mengakhiri sesi sebelum `Connected`. Ketika dua penutup menunggu di callback terakhir, uji 403 dan galat I/O masing-masing mempertahankan satu alasan awal, `ConsentRevoked` atau `Io`. |
| AC-3 · PASS | Pada loopback dan LAN di kedua mode, penutupan dari `TargetBitrate`, `Connected` dan `Message` menghasilkan `Deferred`. Probe menghitung 0, 1 dan 1 koneksi sesuai urutan skenario. Setiap sesi menghasilkan satu `Disconnected(LocalClose)`. Penutupan dari callback terakhir kembali memberi `Deferred`, lalu handle memberi `Complete`. Dua penutupan sebelum jawaban memberi `Complete` tanpa callback. |
| AC-4 · PASS | Port tetap terikat selama callback terakhir menahan kedua penunggu. Sesudah callback kembali, kedua penunggu selesai, antrean video kosong, peer tidak menerima paket dan polling memberi `Closed`. Handle lama membiarkan sesi baru berjalan. Seluruh 60 skenario browser mencatat `port-rebound=true` saat proses probe masih hidup. Pencabutan dan kedaluwarsa izin ICE mencatat `late=0` pada kedua mode. |

## Uji ulang temuan

* [BUG-001](bugs/BUG-001.md) lulus. Setelah gagal kirim dan dua kali tutup, `poll_with` menerima satu `ConsentExpired`. Kedua API polling kemudian memberi `Closed`.
* [BUG-002](bugs/BUG-002.md) lulus. Saat dua pemanggil luar mendahului galat baca, alasan akhir ialah `LocalClose`. Urutan sebaliknya memberi `Io`.
* [BUG-003](bugs/BUG-003.md) lulus. Penutupan oleh observer membatalkan pengiriman target awal ke handler. Observer dan handler masing-masing menerima satu pemberitahuan putus.
* [BUG-004](bugs/BUG-004.md) lulus. Dua kegagalan kirim ke kandidat alternatif mempertahankan sesi dan peer aktif tetap menerima paket. Kegagalan jalur aktif menghasilkan satu `Disconnected(Io)`, lalu `Closed`.
