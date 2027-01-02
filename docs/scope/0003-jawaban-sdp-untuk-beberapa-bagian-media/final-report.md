# 0003 · Jawaban SDP untuk beberapa bagian media

[Scope 0003](../0003-jawaban-sdp-untuk-beberapa-bagian-media.md) **done** · [Spesifikasi 0003](../../specs/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) **Accepted** · Tugas `sdp` · 27 Desember 2026

[Jawaban SDP](../../../packages/rtc/sdp.blood) mempertahankan posisi setiap bagian media. Grup BUNDLE memuat MID yang diterima sesuai urutan tawaran. Aplikasi dapat membaca hasil pilihan lewat `Answer.negotiated` dan mencoba lagi dengan sesi yang sama setelah tawaran gagal di tahap `Bound`.

## Hasil yang dapat diulang

| Kriteria | Pemeriksaan | Hasil |
| --- | --- | --- |
| AC-1 | Audio berport nol tanpa `bundle-only` dan video kedua | Keduanya tetap di posisi semula dengan port nol. Video utama aktif. |
| AC-2 | Audio, video dan DataChannel dengan grup 1 0 2 | Chromium menerima audio `bundle-only`. Kandidat muncul sekali pada video 1. Dua gambar tampil dan pesan kanal dibalas. |
| AC-3 | Amati header paket pertama lalu balik arah video | PT 112, waktu RTP 90.000, ID jeda 9 atau 5 sesuai tawaran dan TWCC 3. Saat video `inactive`, `send_video` menghasilkan `Disabled` dan tidak ada RTP yang dikirim. |
| AC-4 | Ulangi setelah MID ambigu, profil tak didukung dan kegagalan pembentukan jawaban | Tahap `Bound` dipertahankan. Tawaran yang benar berhasil tanpa membuat sesi baru. |

[Verifikasi pengembangan](development-report.md) · [Ulasan independen](review-report.md) · [Pengujian independen](test-report.md) · [Panduan aplikasi](../../panduan-rtc.md#membaca-jawaban-sdp)

## Pelaksanaan

Astra memimpin sesuai keputusan pemilik proyek. Rancangan yang sudah dicentang diadopsi. Tiga subagent Developer GPT-6.3 Astra (high) menangani implementasi dan dua putaran perbaikan. Leader menulis pengujian, mengintegrasikan hasil dan memeriksa aplikasi. Tiga subagent Reviewer GPT-6.2 Sol (high) memeriksa perubahan kode dan perbaikan. Dua subagent Reviewer Sol lainnya memeriksa dokumen penerimaan dan perbaikan ringkasan indeks. Pengujian akhir dijalankan oleh subagent Tester GPT-6.2 Sol (medium). Model dan tingkat penalaran subagent dikonfirmasi lewat metadata Codex.

Keempat temuan pada kode dan tes sudah selesai. Perbaikan mencakup [benturan PT](bugs/BUG-001.md), [arti ID ekstensi](bugs/BUG-002.md), [cakupan kandidat remote](bugs/BUG-003.md) dan [penulisan desimal PT](bugs/BUG-004.md). Sol menyetujui `4526a85`. Pada revisi Tester `2cd00c4`, hanya laporan ulasan yang berubah. Kedua mode Blood, bawaan dan native rilis, masing-masing meluluskan 35 tes tanpa cache. Sebanyak 18 tes khusus 0003 melengkapi 17 tes paket sebelumnya. Chromium meluluskan 19 dari 19 skenario. Semua perintah pengujian pada laporan Tester berakhir dengan kode 0. Pengulangan dengan probe yang dibangun memakai `blood build --release streamlyrtc.probe.main` juga meluluskan 19 skenario Chromium pada kode yang sama, percobaan `f7e6e20b-18bc-46b3-963b-0c16435dcd3a`.

Catatan minor pada indeks ditangani dalam `7c0cfa1`. Ringkasan sesi kini mencatat satu demo, dua fitur selesai dan tiga fitur dalam pengerjaan. Kelima ringkasan area sesuai dengan 26 baris pada [indeks scope](../index.md). [Indeks spesifikasi](../../specs/index.md) mencatat 2 Accepted dan 23 Proposed. Tidak ada perubahan pada kode atau skrip pengujian setelah `4526a85`.

## Batas hasil dan pemulihan

Pengujian memakai Chromium pada satu Mac arm64 dengan loopback dan alamat LAN setempat. Skenario video browser memakai H.264. Negosiasi Opus dan RTX sudah teruji. Pengiriman audio, pengiriman ulang RTX dan pemecahan NAL HEVC mengikuti scope lanjutan. Pengiriman HEVC terbatas pada NAL Annex B utuh yang muat dalam satu paket. Pengujian ini belum mencakup dua perangkat atau browser lain.

Perubahan tidak memerlukan penggabungan dari repositori lain. Semua commit berada di `main` lokal pada repo `streamlyrtc`. Tidak ada push, PR, penggabungan atau migrasi data. Untuk membatalkan perubahan, cari trailer `Scope-Id: 0003-jawaban-sdp-untuk-beberapa-bagian-media` dan gunakan `git revert` dari commit terbaru ke terlama. Pertahankan perubahan lain.

## Riwayat lokal

Semua baris milik tugas `sdp`. Berkas laporan dan temuan berada di direktori ini. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Ringkasan Git | Berkas |
| --- | --- | --- | --- |
| `4a41530c` | develop | feat(rtc): negotiate media slots and apply BUNDLE choices to RTP | `spec 0003`, `ice.blood`, `sdp.blood`, `sdp_answer.blood`, `sdp_media.blood`, `session.blood`, `video.blood` |
| `f20f3e59` | develop | test(rtc): verify SDP retries and first packet negotiation in Chromium | `README.md`, `probe.blood`, `scripts/browser-ipv4.mjs`, `sdp_tests.blood` |
| `2bace1e4` | develop | docs(rtc): record SDP verification against four acceptance criteria | `scope 0003`, `development-report.md` |
| `25b8bace` | review | docs(rtc): record BUNDLE mapping conflicts found by independent review | `review-report.md` |
| `013e9658` | develop | fix(rtc): keep payload and extension mappings consistent across BUNDLE | `sdp.blood`, `sdp_media.blood` |
| `8ca7e2d6` | develop | test(rtc): cover BUNDLE conflicts and remote candidate limits | `bugs/BUG-001.md`, `bugs/BUG-002.md`, `bugs/BUG-003.md`, `development-report.md`, `sdp_tests.blood` |
| `2e1d6f37` | review | docs(rtc): verify BUNDLE repairs and record a payload alias conflict | `review-report.md` |
| `4526a853` | develop | fix(rtc): compare SDP payload identifiers by their decimal value | `bugs/BUG-004.md`, `development-report.md`, `sdp.blood`, `sdp_media.blood`, `sdp_tests.blood` |
| `2cd00c46` | review | docs(rtc): approve corrected payload mapping and integrated SDP changes | `review-report.md` |
| `0a8c8d4c` | test | test(rtc): record full Blood and Chromium acceptance for SDP | `scope 0003`, `test-report.md` |
| `f578b651` | finalize | docs(rtc): mark multi-section SDP done after acceptance | `scope 0003`, `docs/scope/index.md`, `spec 0003`, `docs/specs/index.md` |
| `5f229eda` | review | docs(rtc): record acceptance review and stale session count | `review-report.md` |
| `7c0cfa13` | finalize | docs(rtc): count both completed session scopes in the area summary | `docs/scope/index.md` |
| `74362c54` | review | docs(rtc): confirm the corrected session summary matches the scope table | `review-report.md` |
