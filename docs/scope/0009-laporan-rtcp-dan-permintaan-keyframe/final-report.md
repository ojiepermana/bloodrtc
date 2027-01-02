# Hasil 0009 · Laporan RTCP dan permintaan keyframe

[Scope 0009](../0009-laporan-rtcp-dan-permintaan-keyframe.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0009-laporan-rtcp-dan-permintaan-keyframe.md) diterima. [Panduan aplikasi](../../panduan-rtc.md#membaca-laporan-rtcp-dan-meminta-keyframe) menjelaskan statistik dan tanggung jawab encoder.

| Kriteria | Bukti |
| --- | --- |
| AC-1 | Peer membuka SR video dan audio dengan NTP bersama. Jam RTP maju 90 dan 48 tick per milidetik. Pada 499 ms belum ada laporan baru. Pada 500 ms keduanya terbit, tanpa rentetan setelah jeda panjang. |
| AC-2 | RR untuk SR video yang dikenal memberi 62,5 ms meski waktu NTP melintasi nol. Blok asing, LSR yang hilang dan durasi yang tidak masuk akal mempertahankan sampel. |
| AC-3 | PLI dan FIR berbagi jeda 300 ms. Sesi menerima peminta ke-17 dan tetap mengenali pengulangan nomor dari peminta sebelumnya. |
| AC-4 | SRTCP rusak, tidak autentik dan salinan yang sudah diterima tidak mengubah RTT, penghitung umpan balik atau callback. |

## Penanggung jawab dan bukti

Astra 6.3 memimpin, mengadopsi [rancangan yang sudah selesai](resume-report.md), menulis tes dan mengintegrasikan perubahan. Subagent Sol 6.2 high mengerjakan produksi sebagai tugas terkoordinasi. [Verifikasi](development-report.md) mencakup dua peer IPv4 dan transport native. Tiga subagent Terra 6.1 high melakukan [ulasan independen](review-report.md) atas perubahan dan dua putaran perbaikan [BUG-001](bugs/BUG-001.md). Developer Sol 6.2 high mengulang reproduksi dan Debugger Sol 6.2 high lalu xhigh memperbaikinya. Hasil akhir disetujui pada 00277e3. [Penguji independen](test-report.md) Sol 6.2 medium memakai e9e09b8 dengan kode identik. Model dan tingkat penalaran dikonfirmasi lewat metadata Codex.

## Batas dan pemulihan

Memori riwayat FIR bertambah satu entri per SSRC peminta yang berbeda hingga sesi berakhir. Riwayat pencocokan RTT terbatas pada 64 SR video terakhir yang berhasil dikirim. Proyeksi RTP memakai waktu kirim terakhir, sementara acuan tangkap bersama tetap masuk 0014. Pengujian LAN dilakukan pada satu komputer.

Tidak ada migrasi, push, PR atau penggabungan. Untuk membatalkan fitur, buat revert atas kelompok commit 0009 dari yang terbaru ke terlama, jalankan pemeriksaan dan pengujian Blood, lalu perbarui graf sesuai perubahan.

## Commit lokal

Repositori rtc, cabang main, tugas rtcp, basis `a53944fcc6981f5b1b168593ba61895787f4021f`. Tabel memakai nama berkas relatif terhadap folder laporan untuk dokumen bukti. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `b0a4959a16e3c7b702e7f647f2676cc5ac46db3b` | develop | feat(rtc): match video reports and throttle RTCP keyframe requests | `media.blood`, `native/transport.c`, `session.blood`, `video.blood` |
| `fdc9a72a46411bf9f260d0c08cf6544e3de8e87d` | develop | test(rtc): verify RTCP clocks, compound feedback and replay over IPv4 | `rtcp_tests.blood` |
| `9e02ccf9f1aca51c92dd7bd58c82a03d950fb51b` | develop | docs(rtc): explain feedback handling and record RTCP verification | `README.md`, `scope 0009`, `development-report.md`, `resume-report.md` |
| `0882923975e01b163196a0a3287a0bc229e33be4` | review | docs(rtc): record FIR requester capacity finding | `review-report.md` |
| `673431a3aeaf3991b9b3033c9de07ffc2f7c4651` | develop | fix(rtc): accept new FIR requesters when history fills | `README.md`, `bugs/BUG-001.md`, `development-report.md`, `media.blood`, `rtcp_tests.blood` |
| `4bed24b59a62340585df89208e5b3ade07a2f486` | review | docs(rtc): record FIR history eviction regression | `review-report.md` |
| `00277e3b18e0de8084eb001970296addcb74e7e7` | develop | fix(rtc): retain FIR sequences for the lifetime of the session | `README.md`, `bugs/BUG-001.md`, `development-report.md`, `media.blood`, `rtcp_tests.blood` |
| `e9e09b811f53fadb7f2f0c6774464d42ea217350` | review | docs(rtc): approve per-requester FIR history after regression checks | `review-report.md` |
| `bc82a35e445f5ed2b5eaa09ae698f39dfce5ead3` | test | docs(rtc): record independent RTCP and IPv4 acceptance results | `test-report.md` |
| `b33f7eec667f4ed55a46a4a204234f63f160a262` | finalize | docs(rtc): accept scope 0009 RTCP feedback | `scope 0009`, `docs/scope/index.md`, `spec 0009`, `docs/specs/index.md` |
