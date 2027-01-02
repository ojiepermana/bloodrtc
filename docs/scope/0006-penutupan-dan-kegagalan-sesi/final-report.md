# Hasil scope 0006 · Penutupan dan kegagalan sesi

**AC-1 sampai AC-4 lulus pada 27 Desember 2026.** [Scope](../0006-penutupan-dan-kegagalan-sesi.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0006-penutupan-dan-kegagalan-sesi.md) berstatus Accepted. Lihat [cara menutup sesi](../../panduan-rtc.md#menutup-sesi) untuk membedakan permintaan penutupan dari pelepasan port.

| Kriteria | Perilaku yang diperiksa | Hasil |
| --- | --- | --- |
| AC-1 | Kesalahan sebelum aktivasi | Gagal membuat identitas atau memulai proteksi dan I/O melepas port tanpa pemberitahuan. Setelah AnswerFailed, jawaban berikutnya berhasil pada port yang sama. |
| AC-2 | Urutan dan alasan | Target awal dapat membatalkan Connected. Putus terbit sekali. Uji membedakan PeerClosed, ConsentRevoked, ConsentExpired, LocalClose dan Io. |
| AC-3 | Tutup dari callback dan thread lain | TargetBitrate, Connected, Message dan Disconnected menghasilkan Deferred. Dua penunggu tertahan sampai callback selesai. |
| AC-4 | Umur port dan data | Bind ulang berhasil sebelum proses berakhir. Antrean dibuang, kiriman ditolak dan token lama tidak mengganggu sesi baru. |

[Verifikasi pengembangan](development-report.md) dan [pengujian independen](test-report.md) memuat perintah, hasil dan batas lingkungan. [Ulasan independen](review-report.md) mencatat dua putaran perbaikan. Perubahan meliputi [pengambilan alasan putus](bugs/BUG-001.md), [urutan kegagalan I/O](bugs/BUG-002.md), [tes observer](bugs/BUG-003.md) dan [kegagalan calon ICE](bugs/BUG-004.md). Tidak ada temuan mayor yang tersisa. Git mengonfirmasi bahwa sumber Blood, C, paket dan skrip pengujian sama sejak revisi yang disetujui `4c698d4`.

## Pelaksanaan

Astra 6.3 memimpin dan menulis tes. [Rancangan yang sudah selesai](resume-report.md) diadopsi. Tiga penugasan Developer terkoordinasi memakai Astra 6.3 high. Tiga tinjauan memakai Sol 6.2 high. Tester memakai Sol 6.2 medium. Semua pekerja berjalan sebagai subagent Codex terpisah. Model dan tingkat penalaran diperiksa lewat metadata sesi.

## Riwayat lokal

Repositori rtc, cabang main, tugas lifecycle, basis `6498612c7c8eb7c4b7548c349e70436a086e7afc`. Nama laporan relatif terhadap folder ini. Commit penutup memuat laporan akhir dan graf inkremental. Tidak ada push, PR, penggabungan, rilis atau migrasi.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `586b4d79bcef36a390acab3f547928e2fede4a41` | develop | feat(rtc): serialize callback shutdown and wait for the I/O owner | `spec 0006`, `native/transport.c`, `sdp.blood`, `session.blood`, `transport.blood` |
| `9788199f8aaac63b54923bd8051ce8205a67f348` | develop | test(rtc): exercise session failures, concurrent close and UDP reuse | `probe.blood`, `scripts/browser-ipv4.mjs`, `scripts/session-test.sh`, `session_tests.blood` |
| `638bdcffff499b4b8e2637585ec2b67c94665398` | develop | docs(rtc): explain session ownership and record lifecycle verification | `README.md`, `scope 0006`, `development-report.md`, `resume-report.md` |
| `1bd656b7f73cd03b863761a6ad5899e0fcd3b7d6` | review | docs(rtc): record terminal event and I/O ordering findings | `review-report.md` |
| `006c94955bf8d61acf198f78f8a570e713debc44` | develop | fix(rtc): preserve the pending disconnect for either polling API | `README.md`, `bugs/BUG-001.md`, `session.blood`, `session_tests.blood` |
| `392915936705f576e7e5dd26dce408b244b67d5b` | develop | fix(rtc): retain the first socket failure across concurrent shutdown | `bugs/BUG-002.md`, `native/transport.c`, `scripts/session-test.sh` |
| `fd6aa7763ac990ac4edbfce48c0ffc40a2a77915` | develop | docs(rtc): record observer coverage and terminal event regressions | `bugs/BUG-003.md`, `development-report.md` |
| `dedfeb418014663b7fcf4d09c5ddb515109f664a` | review | docs(rtc): record BUG-004 ICE candidate send regression | `review-report.md` |
| `4c698d4b64850e41c85656034e90659d3bb9a12b` | develop | fix(rtc): isolate failed ICE candidate sends from the active path | `bugs/BUG-004.md`, `development-report.md`, `ice.blood`, `native/transport.c`, `scripts/session-test.sh`, `transport.blood` |
| `bffd5008cf3f9dc7c5d318e6c8237b0f484ea868` | review | docs(rtc): record independent approval of session lifecycle | `review-report.md` |
| `0f897fd02d1e890dcb73328b909606156f67907d` | test | docs(rtc): record independent lifecycle acceptance tests | `scope 0006`, `test-report.md` |
| `066654d47c9111540e8df202eccafc7a1e7f1cf1` | finalize | docs(rtc): accept session shutdown and failure handling for scope 0006 | `scope 0006`, `docs/scope/index.md`, `spec 0006`, `docs/specs/index.md` |

## Batas dan pemulihan

Pemilik I/O harus terus memproses sesi. Callback yang tidak kembali akan menahan penutup dari luar. Handle untuk thread lain tersedia setelah jawaban berhasil. Pemilik sendiri memakai `close(mut session)`. Pemanggil `phase`, `stats` dan `local_port` kini perlu menyediakan layanan Rtc.

Uji Chromium memakai loopback dan alamat LAN pada satu Mac. Kegagalan terpilih disimulasikan di paket sementara. Belum ada bukti untuk dua perangkat fisik atau sistem operasi lain. Jika perlu membatalkan perubahan, kembalikan commit scope ini dari yang terbaru ke yang terlama dengan git revert dan jalankan kembali pemeriksaan Blood, penyedia dan Chromium.
