# Hasil 0008 · Pengiriman H.265 dan Main10

**Keempat kriteria lulus.** [Scope](../0008-pengiriman-h265-dan-main10.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0008-pengiriman-h265-dan-main10.md) diterima. [Panduan pengirim](../../panduan-rtc.md#mengirim-h265-dan-main10) menjelaskan cara memilih profil dan memasok parameter.

| Kriteria | Bukti dari penerima dan pengirim |
| --- | --- |
| AC-1 | SDP dan statistik memilih Main10 profil 2, PT 110, RTX 111. Dekoder menerima gambar 128 × 96 dalam yuv420p10le dengan luminansi 513. |
| AC-2 | Main PT 108, profil absen dan H.264 tersedia sesuai tawaran. Tanpa kandidat cocok, NoVideo mempertahankan sesi Bound tanpa hasil negosiasi. |
| AC-3 | Annex B dan HVCC menghasilkan parameter dalam AP, sebagai NAL terpisah atau FU. Masukan HVCC terpotong mempertahankan paket yang sudah mengantre. |
| AC-4 | Pada batas 1168 byte, dua FU memulihkan 1165 dan 3 byte isi. PT, SSRC dan waktu 90000 tetap sesuai. Hanya paket terakhir membawa marker. |

[Verifikasi](development-report.md), [ulasan](review-report.md) dan [pengujian independen](test-report.md) mencakup perbaikan tes [fmtp](bugs/BUG-001.md) dan [header AP](bugs/BUG-002.md). Kedua temuan ditutup tanpa perubahan produksi. Kode dan tes tetap sama sejak defe441. Penguji memakai revisi 3a724c9.

## Pelaksanaan lokal

Astra 6.3 memimpin serta menulis probe dan tes. [Rancangan](resume-report.md) sudah selesai. Subagent Sol 6.2 high mengerjakan produksi sebagai tugas terkoordinasi. Sol 6.2 medium memeriksa tes tambahan. Dua subagent Terra 6.1 high menilai perubahan dan perbaikan karena Sol dan Astra ikut menulis kode. Sol 6.2 medium menjalankan pengujian independen. Metadata Codex mengonfirmasi setiap rute.

Repositori rtc, main, tugas hevc, basis `bb51345e2edebdfcafc4c1595c8e7e26a0854ef1`. Nama laporan relatif terhadap folder ini. Commit penutup memuat laporan akhir dan graf inkremental. Tidak ada push, PR, penggabungan atau migrasi.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `61bba8ade9f6aff8624bb8106a75a10f6b8f0cd3` | develop | feat(rtc): negotiate Main10 and packetize HEVC access units | `sdp_media.blood`, `session.blood`, `video.blood` |
| `179fa92537117562ae45f306abb1d128eb5352a4` | develop | test(rtc): verify HEVC packet boundaries and decode Main10 over IPv4 | `probe.blood`, `scripts/main10.py`, `scripts/video-test.sh`, `video_tests.blood` |
| `14dfab9f68ce8f2ad40423ec093bb59147b6f09d` | develop | docs(rtc): document HEVC submission and receiver results | `README.md`, `scope 0008`, `development-report.md`, `resume-report.md`, `spec 0008` |
| `b659fa3f52b830a3cd4516afc47b454e3bab3515` | review | docs(rtc): record HEVC negotiation and AP test gaps | `review-report.md` |
| `644dff40dbe60c5d6446d56b42985e23dd9ed873` | develop | test(rtc): cover duplicate and malformed HEVC format parameters | `bugs/BUG-001.md`, `video_tests.blood` |
| `defe4412256eaa07a7f291bca528337485f2c98d` | develop | test(rtc): check independent HEVC layer and temporal minima | `bugs/BUG-002.md`, `development-report.md`, `scripts/video-test.sh` |
| `3a724c9c6ecfff86ef0ac4ad8c94bffe82ba8c68` | review | docs(rtc): approve HEVC format and aggregation test fixes | `review-report.md` |
| `3e17d007d0d6ed9e466472fd30d4f87e3bab0c88` | test | docs(rtc): record independent Main10 and Chromium test results | `scope 0008`, `test-report.md` |
| `edc90255cd4e319963d7d5aee8c2ed9be778dd49` | finalize | docs(rtc): accept scope 0008 HEVC delivery | `scope 0008`, `docs/scope/index.md`, `spec 0008`, `docs/specs/index.md` |

## Batas dan pemulihan

PyAV mendekode Main10 dari penerima IPv4 di satu Mac. Chromium menguji regresi H.264. Dukungan HEVC lintas browser masih perlu diuji. Aplikasi memasok bitstream yang sesuai. SessionStats kini memiliki salinan hasil negosiasi sehingga tidak lagi Copy. VideoFrame tetap Copy dan memicu saran lint ukuran 72 byte. Untuk membatalkan perubahan, gunakan git revert pada commit scope dari terbaru ke terlama lalu ulangi uji Blood, penerima dan Chromium.
