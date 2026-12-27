# Hasil 0021 · Renegosiasi dalam sesi aktif

[Scope](../0021-renegosiasi-dalam-sesi-aktif.md) selesai dan spesifikasi diterima. AC-1 sampai AC-5 lulus. Aplikasi dapat mengubah Opus, arah video dan batas pesan tanpa mengganti koneksi. Revisi yang gagal mempertahankan versi, antrean dan konfigurasi sebelumnya.

[Rancangan](resume-report.md) diadopsi. Metadata host mengonfirmasi Developer Astra 6.3 high, Reviewer Sol 6.2 high dan Tester Sol 6.2 medium sebagai subagen terpisah. Leader Astra juga menulis pemeriksaan native dan tes. [Verifikasi](development-report.md), [ulasan](review-report.md) dan [pengujian](test-report.md) mencakup sumber yang sama. Status akhir dan graf mengikuti pemeriksaan pada 0879279.

Sebanyak 133 tes Blood, 13 tes sesi, 20 tes penerima dan empat skenario Chromium lulus. Dua catatan minor tentang Main10 dan ACK sebagian telah diuji dalam salinan sementara. Kedua pemeriksaan tambahan itu belum menjadi regresi permanen. Chromium memeriksa koneksi awal. Peer Blood menguji revisi secara langsung. Lint memberi peringatan ekspor publik yang belum dipanggil program contoh.

Aplikasi harus membawa jawaban ke peer. Jika signaling gagal setelah penerbitan, tutup sesi bila kedua sisi tidak lagi sinkron. Untuk kembali ke perilaku lama, buat sesi baru saat konfigurasi berubah. Untuk membatalkan perubahan repositori, balikkan commit scope dari yang terakhir lalu ulangi tes dan pembaruan graf.

## Integrasi rtc di main

Tugas revision menggunakan push langsung ke origin/main sesuai persetujuan pengguna. Tidak ada PR atau merge. Commit penutup memuat laporan ini dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `17e69e800d9e135a896c85842c362997fb245327` feat(rtc): apply compatible offers atomically on the connected session | `native/sctp.c`, `renegotiation.blood`, `sdp.blood`, `sdp_answer.blood`, `sdp_media.blood`, `session.blood`, `transport.blood` |
| develop | `afbea9c40ddacceb16cac6de681ebd2cff44069f` test(rtc): verify SRTP continuity and rollback across live revisions | `renegotiation_tests.blood`, `scripts/session-test.sh`, `scripts/video-test.sh`, `transport_tests.blood` |
| develop | `d22f45009eb8bd33f6de84b65ff7e97f77ee6b8f` docs(rtc): document renegotiation and record peer verification | `CHANGELOG.md`, `README.md`, `docs/scope/0021-renegosiasi-dalam-sesi-aktif.md`, `docs/scope/0021-renegosiasi-dalam-sesi-aktif/development-report.md`, `docs/scope/0021-renegosiasi-dalam-sesi-aktif/resume-report.md` |
| review | `0879279d8d1724dfed41a59cc04f6ded7597a1cb` docs(rtc): record independent review of active renegotiation | `docs/scope/0021-renegosiasi-dalam-sesi-aktif/review-report.md` |
| test | `6476eabeefd654be360db35842955f6d4570f4cc` docs(rtc): record renegotiation tests and partial acknowledgement checks | `docs/scope/0021-renegosiasi-dalam-sesi-aktif/test-report.md` |
| finalize | `fad24300ddb26b0f07edd7877bb2b3c188121302` docs(rtc): accept active session renegotiation | `docs/scope/0021-renegosiasi-dalam-sesi-aktif.md`, `docs/scope/index.md`, `docs/specs/0021-renegosiasi-dalam-sesi-aktif.md`, `docs/specs/index.md` |
