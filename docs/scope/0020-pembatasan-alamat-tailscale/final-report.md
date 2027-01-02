# Hasil 0020 · Pembatasan alamat Tailscale

[Scope GA](../0020-pembatasan-alamat-tailscale.md) selesai. [Rancangan](resume-report.md) diadopsi. Developer Sol 6.2 medium menerapkan filter dan Astra 6.3 medium menulis tes. [Verifikasi](development-report.md), [ulasan Terra 6.1 high](review-report.md) dan [pengujian Sol 6.2 medium](test-report.md) lulus pada sumber yang sama. Tidak ada temuan terbuka.

AC-1 dan AC-2 mencakup batas prefiks, kuota, pemilihan tujuan dan pembekuan pengaturan. AC-3 terbukti dengan nol upaya kirim ke B, video tetap ke A dan satu ConsentExpired. AC-4 mempertahankan alamat lokal dan penolakan sidik yang salah. Tes memakai penerjemahan alamat lokal di penyedia UDP uji. Rentang IPv4 juga digunakan di luar Tailscale. Lihat [panduan aplikasi](../../panduan-rtc.md#membatasi-alamat-peer).

Main pada 668e100 lulus 130 tes Blood, 12 tes sesi, 19 tes video dan 6 sesi Chromium. Perubahan sesudahnya terbatas pada laporan, status dan graf. Pengguna meminta push langsung ke origin/main tanpa PR. Untuk membatalkan fitur, nonaktifkan opsi sebelum negosiasi atau buat sesi baru. Untuk membatalkan perubahan repositori, balikkan commit scope dari yang terakhir, jalankan tes dan perbarui graf.

## Integrasi rtc pada main

Tugas filter. Commit penutup mencakup laporan ini dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `37ebb43873ee1e05958e98add6c879200576f937` feat(rtc): restrict peer paths to Tailscale address ranges on request | `address.blood`, `ice.blood`, `sdp.blood`, `session.blood` |
| develop | `def2335e2925df78c297a6299a5f137f116a1bbd` test(rtc): exercise restricted peer selection and consent over UDP | `ice_tests.blood`, `scripts/session-test.sh` |
| develop | `da88f89222f2e80ad4e4a8f7218f572da8361c78` docs(rtc): document address restrictions and runtime evidence | `CHANGELOG.md`, `README.md`, `docs/scope/0020-pembatasan-alamat-tailscale.md`, `docs/scope/0020-pembatasan-alamat-tailscale/development-report.md`, `docs/scope/0020-pembatasan-alamat-tailscale/resume-report.md` |
| develop | `8b859d2002f710406513ecf61ee864b22f7fe636` docs(rtc): trace integrated filter verification to implementation commits | `docs/scope/0020-pembatasan-alamat-tailscale/development-report.md` |
| review | `668e1008de36029234fc2fc8d583cc1fdaef0705` docs(rtc): record independent review of peer filtering | `docs/scope/0020-pembatasan-alamat-tailscale/review-report.md` |
| test | `19ad3f297b29074f335f7076ac193bdc67bd1cc2` docs(rtc): record restricted session and browser regression results | `docs/scope/0020-pembatasan-alamat-tailscale/test-report.md` |
| finalize | `7c4cf311196b0e9ed95d2f5c0ceb6ddafd898982` docs(rtc): accept scope 0020 Tailscale address restrictions | `docs/scope/0020-pembatasan-alamat-tailscale.md`, `docs/scope/index.md`, `docs/specs/0020-pembatasan-alamat-tailscale.md`, `docs/specs/index.md` |
