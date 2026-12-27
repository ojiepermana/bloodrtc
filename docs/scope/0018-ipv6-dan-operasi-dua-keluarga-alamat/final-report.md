# Hasil 0018 · IPv6 dan operasi dua keluarga alamat

[Scope 0018](../0018-ipv6-dan-operasi-dua-keluarga-alamat.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0018-ipv6-dan-operasi-dua-keluarga-alamat.md) diterima. Satu port UDP melayani IPv4 dan IPv6. Jika bind dua keluarga gagal, sesi mencoba IPv4.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Empat sesi Chromium menampilkan video dan membalas input lewat dua keluarga pada loopback dan alamat LAN. |
| AC-2 | IPv4 terpetakan tidak menggandakan tujuan. Port berbeda mempertahankan transaksi terpisah. |
| AC-3 | Simulasi kegagalan bind menyisakan IPv4. NoAddress memungkinkan percobaan ulang. |
| AC-4 | Hanya 16 penerima UDP sah pertama mendapat pemeriksaan. |

[Rancangan diadopsi](resume-report.md). Developer Sol 6.2 high dan pemimpin Astra 6.3 medium menyelesaikan [implementasi dan verifikasi](development-report.md). [Reviewer Terra 6.1 high](review-report.md) menyetujui perubahan tanpa temuan. [Tester Sol 6.2 medium](test-report.md) membuktikan 122 tes Blood, 10 tes sesi, 19 tes penerima dan empat sesi browser rilis. Pemimpin menguji 38 regresi Chromium IPv4. Sumber yang ditinjau dan diuji tetap sama setelah pembaruan status.

Bukti terbatas pada macOS arm64 di satu komputer. Aplikasi tetap bertanggung jawab atas ketersediaan alamat. IPv6 yang memerlukan penanda zona tidak didukung. Tidak ada migrasi penyimpanan. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, ulangi tes dan perbarui graf inkremental.

## Integrasi

Repositori rtc, main, tugas dual. Pengguna meminta push langsung ke origin/main tanpa PR. Commit penutup memuat laporan ini dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `f7299a32b9511871709aca9b723a8c9cedf68510` feat(rtc): serve IPv4 and IPv6 on one UDP port with canonical ICE endpoints | `address.blood`, `ice.blood`, `ice_tests.blood`, `native/transport.c`, `pacer_tests.blood`, `probe.blood`, `rtx_tests.blood`, `scripts/session-test.sh`, `scripts/video-test.sh`, `sdp.blood`, `sdp_answer.blood`, `sdp_tests.blood`, `session.blood`, `session_tests.blood`, `transport.blood`, `transport_tests.blood` |
| develop | `0058ed0f74cf70193ec4b9f7a2d0d2e703ff5031` test(rtc): verify dual family video and input with Chromium | `scripts/browser-ipv4.mjs` |
| develop | `b71caa25c546bf9cee2a2c59c5d49f7a7034ffec` docs(rtc): describe dual transport and record scope 0018 verification | `README.md`, `docs/scope/0018-ipv6-dan-operasi-dua-keluarga-alamat.md`, `development-report.md`, `resume-report.md`, `docs/specs/0018-ipv6-dan-operasi-dua-keluarga-alamat.md` |
| review | `2d10c9175115f5a591b7b93c91652c46350ef6f6` docs(rtc): record independent review of dual transport | `review-report.md` |
| test | `2a5460725c035732282d4515abe2ce2ede9a4cbe` docs(rtc): record dual family acceptance and Chromium regression results | `test-report.md` |
| finalize | `9b9593646628c1373c284a5adf400c3ac7e54935` docs(rtc): accept scope 0018 IPv4 and IPv6 support | `docs/scope/0018-ipv6-dan-operasi-dua-keluarga-alamat.md`, `docs/scope/index.md`, `docs/specs/0018-ipv6-dan-operasi-dua-keluarga-alamat.md`, `docs/specs/index.md` |
