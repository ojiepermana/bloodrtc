# Hasil 0023 · Statistik sesi untuk aplikasi

[Scope](../0023-statistik-sesi-untuk-aplikasi.md) selesai. [Spesifikasi](../../specs/0023-statistik-sesi-untuk-aplikasi.md) diterima. AC-1 dan AC-4 mencakup salinan status, revisi audio dan pembacaan hingga callback putus. AC-2 dan AC-3 membedakan penerimaan frame, upaya SR, keberhasilan UDP serta pembuangan. Peer mencatat 2.202 byte video termasuk 802 RTX dan 120 byte audio terpisah.

## Bukti dan batas penggunaan

[Rancangan](resume-report.md) diadopsi. Leader Astra 6.3 menulis implementasi dan tes. Developer Astra 6.3 high memeriksa migrasi dan menjalankan tes terarah. [Verifikasi](development-report.md) mencakup 38 skenario Chromium serta empat skenario dua keluarga alamat. [Reviewer Sol 6.2 high](review-report.md) menyetujui 6eed1d0..fcd97d7 dengan dua saran minor. Kedua pemeriksaan tambahan lulus dalam salinan terisolasi dan belum menjadi bagian rangkaian standar. [Tester Sol 6.2 medium](test-report.md) menguji 667889f dengan sumber yang sama. Metadata Codex mengonfirmasi ketiga subagen.

Sebanyak 139 tes Blood dan 14 tes sesi lulus. Setelah satu kegagalan awal di skenario 0013 tanpa audio, dua pengulangan oleh Tester dan satu oleh Leader lulus 23/23 tanpa perubahan sumber. Penyebab awal belum diketahui. Tiga tes khusus 0023 lulus dalam lima putaran tanpa cache.

Panggilan pemilik kini memakai `stats(session)?`. Tangani galat Closed setelah penutupan dan periksa nilai opsional profile_level_id sebelum menyiapkan H.264. Penerimaan oleh soket lokal tidak menjamin dekode di peer. Pengukuran ini menggunakan peer lokal dan LAN. Lint keluar 1 dengan diagnostik identik pada revisi awal dan akhir.

Untuk membatalkan perubahan, balikkan commit scope dari yang terakhir, kembalikan pemanggil ke tanda tangan sebelumnya, jalankan kembali tes dan perbarui graf.

## Integrasi rtc

Tugas statistics di main menggunakan push langsung ke origin/main tanpa PR atau merge. Commit penutup memuat laporan ini dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `fcd97d7734c4ad04f013886f15974cf89500e3d2` feat(rtc): expose complete session snapshots and count queued frames | `README.md`, `audio_tests.blood`, `bwe_tests.blood`, `docs/scope/0023-statistik-sesi-untuk-aplikasi.md`, `docs/scope/0023-statistik-sesi-untuk-aplikasi/development-report.md`, `docs/scope/0023-statistik-sesi-untuk-aplikasi/resume-report.md`, `ice_tests.blood`, `media_clock_tests.blood`, `migration_tests.blood`, `mixed_tests.blood`, `pacer_tests.blood`, `probe.blood`, `producer.blood`, `renegotiation_tests.blood`, `rtcp_tests.blood`, `rtx_tests.blood`, `scripts/session-test.sh`, `scripts/video-test.sh`, `sdp_media.blood`, `session.blood`, `session_tests.blood`, `transport_tests.blood`, `video.blood`, `video_tests.blood` |
| review | `667889fd72cb72fa47fd4779286e1fe7320f6d55` docs(rtc): record independent snapshot review and lifecycle checks | `docs/scope/0023-statistik-sesi-untuk-aplikasi/development-report.md`, `docs/scope/0023-statistik-sesi-untuk-aplikasi/review-report.md` |
| test | `952dfbe854f40aa76f174259866a509ba8e41bba` docs(rtc): record session statistics acceptance and regression results | `docs/scope/0023-statistik-sesi-untuk-aplikasi/test-report.md` |
| finalize | `2285dcfe9cb336dbd86d70aa07b1dc2c9cb4d72e` docs(rtc): accept the session statistics contract | `docs/scope/0023-statistik-sesi-untuk-aplikasi.md`, `docs/scope/index.md`, `docs/specs/0023-statistik-sesi-untuk-aplikasi.md`, `docs/specs/index.md` |
