# Hasil 0007 · Pengiriman H.264

**AC-1 sampai AC-4 lulus.** [Scope](../0007-pengiriman-h264.md) selesai pada tingkat Beta dan [spesifikasi](../../specs/0007-pengiriman-h264.md) diterima. [Cara mengirim gambar](../../panduan-rtc.md#mengirim-h264) mencakup pilihan codec, format dan umur buffer.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Jawaban dan RTP memilih PT 108. Profil 64001f menang dan waktu RTP tetap 90000. |
| AC-2 | Penerima mendapatkan NAL identik dari AVCC dan Annex B. Ekor terpotong serta header parameter rusak ditolak tanpa memakai nomor urut. |
| AC-3 | IDR 3000 byte memerlukan empat paket dengan STAP-A atau lima dengan parameter terpisah. SPS besar dipecah sebelum PPS dan gambar. |
| AC-4 | Penerima menyusun ulang isi FU-A, mencocokkan marker terakhir dan memeriksa urutan 65535, 0, 1. Antrean menerima tepat 2048 paket. |

[Verifikasi](development-report.md), [ulasan](review-report.md) dan [hasil uji](test-report.md) mencatat pengamatan di IPv4. [Parameter cacat](bugs/BUG-001.md) dan [kapasitas antrean](bugs/BUG-002.md) mendapat tes regresi. Kode produksi, probe dan pengujian tetap sama sejak 9ce96eb.

## Pelaksanaan lokal

Astra 6.3 memimpin dan menulis tes. [Rancangan](resume-report.md) sudah selesai sebelum tugas ini. Sol 6.2 medium mengerjakan produksi dan memeriksa perbaikan tes dalam dua penugasan. Terra 6.1 high memeriksa perubahan dan penyelesaian temuan secara terpisah karena kedua keluarga lainnya menulis kode. Sol 6.2 medium menjalankan uji independen. Semua pekerja memakai subagent Codex. Metadata sesi mengonfirmasi rute.

Repositori rtc, cabang main, tugas h264, basis `d5a3652ccfa265b03bfd9abc12acf32f4474b9cc`. Nama laporan relatif terhadap folder ini. [Catatan awal](resume-report.md) menjelaskan perbedaan ID commit produksi. Commit penutup berisi laporan akhir dan graf. Tidak ada push, PR, penggabungan atau migrasi.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `e723d6a600a3a58ca4788b76b61efd5b58eb2bbf` | develop | feat(rtc): select video codec and packetize H.264 keyframe parameters | `session.blood`, `video.blood` |
| `4057b2c0a16df600dc7c5f11a6f3c706329f2a40` | develop | test(rtc): reconstruct H.264 over SRTP and decode AVCC in Chromium | `probe.blood`, `scripts/browser-ipv4.mjs`, `scripts/video-test.sh`, `transport_tests.blood`, `video_tests.blood` |
| `7da9ff90c48fc305a5f550d3d4b84d753b1a7af2` | develop | docs(rtc): explain H.264 submission and record receiver verification | `README.md`, `scope 0007`, `development-report.md`, `resume-report.md` |
| `8377900a428db656a5628cbdfe9fcce108db857a` | review | docs(rtc): record missing H.264 rejection and capacity tests | `review-report.md` |
| `9ce96eb1809a09206c897452b079442b20ae0601` | develop | test(rtc): verify malformed parameters and exact H.264 queue admission | `bugs/BUG-001.md`, `bugs/BUG-002.md`, `development-report.md`, `video_tests.blood` |
| `11d22dc478945ae446ff34117f945cfb888d7aff` | review | docs(rtc): approve H.264 rejection and reservation coverage | `review-report.md` |
| `ca0a568f93c3baffdb5d13ec8a0541351127e9ed` | test | docs(rtc): record independent H.264 acceptance tests | `scope 0007`, `test-report.md` |
| `a7c11e968f06d5cfc8619a2a4fced0d427cea06a` | finalize | docs(rtc): accept H.264 delivery for scope 0007 | `scope 0007`, `docs/scope/index.md`, `spec 0007`, `docs/specs/index.md` |

## Batas dan pemulihan

Uji memakai IPv4 pada satu Mac. Profil bitstream menjadi tanggung jawab encoder. HVCC menunggu 0008. VideoFrame tetap Copy untuk kompatibilitas dan memicu saran lint karena berukuran 72 byte. Untuk membatalkan perubahan, gunakan git revert pada commit scope dari terbaru ke terlama lalu ulangi pemeriksaan Blood, uji penerima dan Chromium.
