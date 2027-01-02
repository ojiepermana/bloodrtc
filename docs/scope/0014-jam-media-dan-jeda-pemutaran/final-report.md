# Hasil 0014 · Jam media dan jeda pemutaran

[Scope 0014](../0014-jam-media-dan-jeda-pemutaran.md) selesai pada tingkat Beta. Aplikasi dapat menetapkan [jam tangkap bersama](../../panduan-rtc.md#menyamakan-jam-audio-dan-video) setelah negosiasi sampai antrean menerima media pertama. Tanpa acuan yang bisa dipakai, tiap pengirim memproyeksikan waktu dari paket terakhir yang berhasil dikirim.

| Kriteria | Bukti penerimaan |
| --- | --- |
| AC-1 | Pada 1,017 detik, penerima membaca 91.530 tick video dan 48.816 tick audio. Acuan 999.999 ns menjaga sisa pecahan tick. |
| AC-2 | Saat kalender maju 10 detik dan jam monoton tetap, NTP berubah dan timestamp RTP tetap 99.000 dan 52.800. |
| AC-3 | Penerima membaca ekstensi ID 5 saat disepakati dan header biasa tanpa ID. Tekanan antrean 40 ms dengan kehilangan 2 persen pada RTT 10 ms menghasilkan maksimum 130 ms. |
| AC-4 | Batas audio turun dari 350 ms menjadi nol setelah 2 detik. Setelah gangguan reda lebih dari 3 detik, batas jaringan kembali ke 20 ms, termasuk setelah pembaruan ICE dengan RTT nol. |

## Pelaksanaan dan batas

Astra 6.3 medium [mengadopsi rancangan](resume-report.md), menulis tes dan [memverifikasi sesi](development-report.md). Dua Developer Astra 6.3 high mengerjakan implementasi dan perbaikan secara terpisah. [Reviewer pertama](review-report.md) menemukan [BUG-001](bugs/BUG-001.md). Debugger Sol 6.2 high membuktikannya di salinan sementara. Reviewer baru menyetujui perbaikan. Kedua Reviewer memakai Sol 6.2 high. Metadata sesi mengonfirmasi seluruh peran.

[Tester Sol 6.2 medium](test-report.md) menguji revisi `f0b3d04`. Seluruh 113 tes Blood, 16 tes penerima termasuk Main 10, lima tes transport dan pembanding SDP lulus. Astra menjalankan 30 skenario Chromium pada sumber yang sama. Dua skenario BUNDLE masing-masing menerima 50 paket Opus, membaca laporan kedua media dan mendekode dua gambar. Lint masih memberi saran lama tentang ukuran VideoFrame. Pengujian IPv4 lokal dan LAN pada satu komputer mengukur paket dan dekode. Waktu tampil aktual bergantung pada browser.

## Integrasi

Repositori rtc, cabang main, tugas clock. Publikasi langsung ke origin/main sesuai izin pengguna, tanpa PR, penggabungan atau migrasi. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, jalankan ulang pengujian dan perbarui graf secara inkremental. Commit penutup memuat laporan ini dan graf.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `53d826cf3da4e403873165ccce293f3892a32c7c` feat(rtc): project shared media clocks and adapt video playout delay | `bitrate.blood`, `ice.blood`, `media.blood`, `media_clock_tests.blood`, `native/transport.c`, `pacer.blood`, `rtcp_tests.blood`, `scripts/video-test.sh`, `session.blood`, `transport.blood`, `transport_tests.blood`, `video.blood` |
| develop | `e1f5f07ea71f63a9a36829ecfd101a670942a377` docs(rtc): explain clock setup and record receiver verification | `README.md`, `docs/scope/0014-jam-media-dan-jeda-pemutaran.md`, `development-report.md`, `resume-report.md`, `docs/specs/0014-jam-media-dan-jeda-pemutaran.md` |
| review | `2826e4596284e0a4f392996659a7871051ce48ef` docs(rtc): record independent clock review and zero RTT finding | `review-report.md` |
| develop | `9faf42a9f660d2ec85afe833a7100d13c76dc78e` fix(rtc): retain positive RTT across same-millisecond ICE renewals | `bugs/BUG-001.md`, `development-report.md`, `ice.blood`, `media_clock_tests.blood` |
| review | `f0b3d04bfa6cfd1abadfb9b6ea6bac2f09592f82` docs(rtc): approve ICE timing fix after independent review | `review-report.md` |
| test | `acb1e175f48ec1d06bedd37847daa3c0ce1e0c91` docs(rtc): record media clock acceptance and browser regression | `test-report.md` |
| finalize | `3db03dcf6e3e3875cbdc5e56470cd5c637318e1f` docs(rtc): accept scope 0014 media timing | `docs/scope/0014-jam-media-dan-jeda-pemutaran.md`, `docs/scope/index.md`, `docs/specs/0014-jam-media-dan-jeda-pemutaran.md`, `docs/specs/index.md` |
