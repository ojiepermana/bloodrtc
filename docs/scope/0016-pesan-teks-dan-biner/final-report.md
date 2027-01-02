# Hasil 0016 · Pesan teks dan biner

[Scope 0016](../0016-pesan-teks-dan-biner.md) selesai pada tingkat Beta. Aplikasi dapat [mengirim teks dan biner](../../panduan-rtc.md#mengirim-teks-dan-biner), termasuk pesan kosong. Sukses berarti salinan masuk antrean sesi. Aplikasi perlu terus menjalankan `poll`.

| Kriteria | Bukti |
| --- | --- |
| AC-1 | Chromium membedakan teks, biner dan kedua jenis kosong. Penerima Blood memperoleh isi utuh sekali melalui callback. |
| AC-2 | Empat tawaran memberi batas 65.536, 1.024, 262.144 dan 262.144 byte. Rakitan 262.145 byte dibuang tanpa mengganggu pesan berikutnya. |
| AC-3 | Sebanyak 80 fragmen membawa isi asli 81.920 byte. Penanda mengikuti pesan itu. Saat slot kurang, kedua entri tetap di tempat sampai pengiriman bisa dilanjutkan. |
| AC-4 | Ukuran, kesiapan, kapasitas dan penutupan memberi galat terpisah. Penolakan entri tambahan mempertahankan seluruh 32 pesan kosong atau dua pesan 256 KiB. |

## Pelaksanaan dan batas bukti

Metadata Codex mengonfirmasi Astra 6.3 medium sebagai pemimpin. [Rancangan diadopsi](resume-report.md). Developer Astra 6.3 high menangani implementasi terkoordinasi. Pemimpin menulis tes dan [memverifikasi aplikasi](development-report.md). Ulasan pertama Sol 6.2 high meminta [tes tambahan](bugs/BUG-001.md). Developer baru Astra 6.3 high memeriksa tes itu. [Reviewer baru Sol 6.2 high](review-report.md) menyetujui `5596918..8dbeaff`. [Tester Sol 6.2 medium](test-report.md) memeriksa `801f95a` pada sidik revisi `b5f77c671fc2fb4b967690748832a8fee2a5bf385f984f8cbb6025c60769021a`.

Pemimpin menjalankan 38 skenario Chromium 161.0.8219.4 pada `eaaef35` dengan ID `e988fb93-8d39-45cf-bf6b-20a9968f5830`. Semua lulus. Perubahan berikutnya terbatas pada tes penerima terisolasi dan dokumentasi. Enam skenario pesan lulus kembali dengan ID `486e33fb-4d9b-4d63-be74-8723f245a4e1`. Hasil ini terbatas pada IPv4 lokal dan LAN di satu komputer. Pemulihan paket lanjutan masuk scope 0017. Lint masih memberi saran lama tentang ukuran VideoFrame.

## Integrasi

Repositori rtc, cabang main, tugas messages. Pengguna mengizinkan push langsung ke origin/main tanpa PR. Tidak ada migrasi. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, ulangi tes dan perbarui graf secara inkremental. Commit penutup memuat laporan ini dan graf.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `93cd64741b0c7b1e2cbd10742911672b2b0bee23` feat(rtc): queue text and binary messages with bounded SCTP fragmentation | `datachannel.blood`, `native/sctp.c`, `session.blood` |
| develop | `fb6ecb758566a843bbcccef50dd1925371cb7c09` test(rtc): verify message types, queue limits and fragment integrity | `probe.blood`, `scripts/browser-ipv4.mjs`, `scripts/sctp_test.c`, `session_tests.blood`, `transport_tests.blood` |
| develop | `eaaef352e850b105b22c040b6fe13759c5898e83` docs(rtc): describe message delivery and record scope 0016 verification | `README.md`, `docs/scope/0016-pesan-teks-dan-biner.md`, `development-report.md`, `resume-report.md`, `docs/specs/0016-pesan-teks-dan-biner.md` |
| develop | `8dbeaff8395ba5f9101307383f39f42ef27e2333` test(rtc): hold the session queue head under fragment pressure | `bugs/BUG-001.md`, `development-report.md`, `scripts/video-test.sh` |
| review | `801f95a25119aa58a10d7a5d8343563a1a5c2932` docs(rtc): record independent review and queue retry evidence | `review-report.md` |
| test | `b97be2e4b00f11252343ec7298892022cbd511ef` docs(rtc): record scope 0016 acceptance and regression runs | `test-report.md` |
| finalize | `4b926023b40ebee95e8051eb7be8e6faadd824bd` docs(rtc): accept scope 0016 text and binary messaging | `docs/scope/0016-pesan-teks-dan-biner.md`, `docs/scope/index.md`, `docs/specs/0016-pesan-teks-dan-biner.md`, `docs/specs/index.md` |
