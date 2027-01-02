# Verifikasi pengembangan 0006

Tugas lifecycle pada main. Developer Astra 6.3 (high, subagent dev6) mengimplementasikan sesi dalam 586b4d7. Leader Astra 6.3 menulis tes 9788199 di thread utama. Metadata Codex mengonfirmasi model keduanya. Rancangan diadopsi dari baris 11. [Panduan aplikasi](../../panduan-rtc.md#menutup-sesi) mencatat kebutuhan layanan Rtc dan kewajiban pemilik I/O.

| Kriteria | Pengamatan pada sumber 9788199 | Bukti |
| --- | --- | --- |
| AC-1 | Gagal membuat identitas, menyiapkan peran atau memulai I/O melepas port tanpa memanggil observer. Setelah AnswerFailed, soket masih dimiliki sesi dan jawaban berikutnya berhasil. | [Paket uji sementara](../../../scripts/session-test.sh), 5/5 debug dan release |
| AC-2 | Pemberitahuan target dapat membatalkan Connected. Penutupan DTLS sah menghasilkan satu PeerClosed. Jika datagram 403 sudah menunggu, kegagalan baca lebih dahulu memberi Io. Jika berhasil dibaca, sesi memberi ConsentRevoked. | Uji dua soket dan [tes sesi](../../../packages/rtc/session_tests.blood) |
| AC-3 | Penutupan dari TargetBitrate, Connected, Message dan pemberitahuan terminal memberi Deferred. Dua thread menunggu selama callback terakhir. | [Probe](../../../tools/probes/probe.blood), Chromium 161, eksekusi 98ba3472-fb1f-4bef-9a44-2c911530ace6, enam skenario terpilih di loopback dan LAN lokal |
| AC-4 | Bind ulang berhasil saat proses masih hidup. Panggilan berikutnya ditolak, antrean kosong, peer tidak menerima datagram tertunda dan handle lama tidak menutup sesi baru. | Enam hasil DEFERRED, CLOSED 0 0 dan port-rebound=true. Pengamatan langsung pada soket uji |

Semua perintah berikut keluar 0. Pemeriksaan akhir mencakup `blood check`, `blood lint` (nol temuan setelah probe menggunakan handle), `BLOOD_NO_VERDICT_CACHE=1 blood test` (62/62), `scripts/session-test.sh` dengan dan tanpa `--release --engine native`, `node --check scripts/browser-ipv4.mjs`, kompilasi C11 dengan `-Wall -Wextra -Werror` dan lima kelompok uji transport C. Verifikasi Chromium memakai salinan sementara skrip dengan daftar skenario target, callback dan message. Simulasi kegagalan hanya ada di salinan paket uji. Tidak ada dependensi atau migrasi baru.

## Perbaikan setelah ulasan

Subagent fix6 (GPT-6.3 Astra high, dikonfirmasi metadata Codex) memperbaiki dua temuan mayor. Leader menambahkan regresi untuk keduanya dan satu tes observer. [BUG-001](bugs/BUG-001.md) dan [BUG-002](bugs/BUG-002.md) gagal sebelum perubahan dan lulus sesudahnya. [BUG-003](bugs/BUG-003.md) memeriksa tiga panggilan dengan observer aktif. Perintah verifikasi di atas kembali keluar 0 dengan 63/63 tes Blood, 7/7 tes penyedia di kedua mode dan enam skenario Chromium (7e5550f4-5fdf-432b-9fae-8c47b8ec3464). Tidak ada perubahan kontrak desain.

## Jalur ICE alternatif

Subagent fix6b (GPT-6.3 Astra high, metadata Codex) memisahkan kegagalan pengiriman kandidat dari galat permanen jalur aktif. [BUG-004](bugs/BUG-004.md) terkonfirmasi sebelum perbaikan lalu lulus. Semua perintah di atas kembali keluar 0. Hasil akhir pengembangan mencakup 63/63 tes Blood, 8/8 tes penyedia di kedua mode dan enam skenario Chromium (316acc13-3735-4c06-8759-b4b14217fba1).
