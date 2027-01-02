# Hasil 0011 · Antrean dan pengaturan laju video

[Scope 0011](../0011-antrean-dan-pengaturan-laju-video.md) selesai pada tingkat Beta. [Panduan aplikasi](../../panduan-rtc.md#mengatur-antrean-dan-laju-video) menjelaskan MTU, penolakan satu frame dan pemulihan.

| Kriteria | Bukti penerimaan |
| --- | --- |
| AC-1 | Penerima membuka 20, 26 dan 30 fragmen dari frame yang sama dengan MTU 60 dan konfigurasi ekstensi berbeda. |
| AC-2 | Saat hanya 19 slot tersisa, nomor RTP dan TWCC tetap. Dengan 20 slot tersedia, seluruh frame diterima. |
| AC-3 | Laju awal 7 Mbps memberi kapasitas 10.500 byte. Tiga jenis gangguan UDP menghasilkan tiga pasang percobaan identik dan tiga sukses, total 96 byte. |
| AC-4 | Dua slot lama dilepas pada 151 ms. Video baru sampai dan pemulihan yang tertahan tersedia pada 300 ms. Dua penolakan 2.049 paket dalam satu putaran menurunkan target sekali dari 4 menjadi 3 Mbps. |

## Pelaksanaan

Astra 6.3 medium memimpin, [mengadopsi rancangan](resume-report.md) dan menulis tes. Sol 6.2 high mengerjakan [implementasi terkoordinasi](development-report.md). Terra 6.1 high [menyetujui](review-report.md) seluruh perubahan 8b8079d..fb12ba4. Sol 6.2 medium [menguji](test-report.md) 90d6032 dengan kode sumber yang sama. Metadata sesi Codex mengonfirmasi model dan tingkat penalaran masing-masing.

## Batas dan pemulihan

Uji IPv4 memakai loopback dan alamat LAN satu komputer. Gangguan soket dan waktu ambang disimulasikan di salinan uji, lalu peer membuka paket SRTP yang benar-benar dikirim. Beban dan RTT terkendali mendahului estimasi bandwidth 0012. Lint menyisakan saran lama tentang ukuran VideoFrame.

Tidak ada migrasi, PR atau penggabungan. Publikasi langsung ke main mengikuti persetujuan pengguna. Untuk membatalkan, balikkan commit 0011 dari terbaru ke terlama, jalankan ulang uji Blood, penerima, transport dan Chromium, lalu perbarui graf inkremental.

## Commit lokal

Repositori rtc, cabang main, tugas pacer, basis `8b8079d8524f4592f3b1cad2873d82342f7eccc9`. Tabel memakai nama berkas relatif terhadap folder laporan untuk dokumen bukti. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `e0a017a0dab597d652e1cf860768de5c8d8c9826` | develop | feat(rtc): reserve complete frames and pace video through UDP stalls | `native/transport.c`, `pacer.blood`, `rtx.blood`, `session.blood`, `transport.blood`, `video.blood` |
| `3ef87c2da462a8cdaffa07bfc5e8c80b3e8c857b` | develop | test(rtc): exercise queue limits and timed UDP retries over IPv4 | `pacer_tests.blood`, `scripts/video-test.sh` |
| `fb12ba46a6d41e0098384db3992bc1d1a6a8145d` | develop | docs(rtc): document video pacing and IPv4 verification | `README.md`, `scope 0011`, `development-report.md`, `resume-report.md`, `spec 0011` |
| `90d603212a4ec22d4ec3d09c425a6a3a598a7dd8` | review | docs(rtc): record independent approval of video pacing | `review-report.md` |
| `4ec218db4b54f3a14b315639a74e57fbbdc8b46b` | test | docs(rtc): record independent video queue acceptance results | `test-report.md` |
| `fd921177078598690cd7b41ab81c8b098922b8f7` | finalize | docs(rtc): accept scope 0011 video queue and pacing | `scope 0011`, `docs/scope/index.md`, `spec 0011`, `docs/specs/index.md` |
