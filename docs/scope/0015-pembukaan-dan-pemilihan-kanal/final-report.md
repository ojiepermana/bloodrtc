# Hasil 0015 · Pembukaan dan pemilihan kanal

[Scope 0015](../0015-pembukaan-dan-pemilihan-kanal.md) selesai pada tingkat Beta. [Aplikasi](../../panduan-rtc.md#memilih-kanal-balasan) dapat membedakan transport yang siap mengirim video, asosiasi pesan yang terhubung dan kanal yang siap menerima balasan.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Asosiasi pulih setelah INIT_ACK dan COOKIE_ACK pertama hilang. Kedua peran DTLS berhasil bertukar pesan dengan Chromium. |
| AC-2 | Paket cacat dan cookie kedaluwarsa ditolak. ACK yang tertunda menghasilkan satu pemberitahuan setelah antrean kembali tersedia. |
| AC-3 | Browser menerima balasan pada control, input, input lalu again. Selama hanya mouse yang terbuka atau setelah input ditutup, percobaan membalas menghasilkan NotReady. |
| AC-4 | ABORT dan SHUTDOWN sah menghentikan data. Penerima tetap dapat memeriksa isi video lewat SRTP. |

## Pelaksanaan

Metadata Codex mengonfirmasi pemimpin Astra 6.3 medium dan tiga subagent terpisah. Pemimpin [mengadopsi rancangan](resume-report.md), menulis tes dan [memverifikasi aplikasi](development-report.md). Developer Astra 6.3 high mengerjakan implementasi. [Reviewer Sol 6.2 high](review-report.md) menyetujui rentang `d3e4841..f5c401d` tanpa temuan terbuka. [Tester Sol 6.2 medium](test-report.md) menguji `43169b4`. Sidik revisi alur yang diuji adalah `b4328ef594c41a13f8d419bb6e90c4441710bc2527297f3c5011363bb15e0513`.

Pemimpin menjalankan `node scripts/browser-ipv4.mjs` pada sumber yang sama. Seluruh 32 skenario Chromium 161.0.8219.4 lulus. Dua skenario multikanal masing-masing menerima enam pesan di aplikasi dan mendekode dua gambar di browser. Perbandingan SHA-256 mencakup berkas Blood, kedua penyedia native dan skrip uji terkait. Lingkup browser terbatas pada IPv4 lokal dan alamat LAN satu komputer. Kalender tes cookie hanya berlaku di proses uji. Lint masih memberi saran lama tentang ukuran VideoFrame.

## Integrasi

Repositori rtc, cabang main, tugas channel. Publikasi yang diizinkan langsung ke origin/main tanpa PR atau penggabungan. Tidak ada migrasi. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, jalankan lagi rangkaian tes dan perbarui graf secara inkremental. Commit penutup memuat laporan ini dan graf.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `e26a90d91d07f14dfa59ab4426ec13ec9b11a231` feat(rtc): track SCTP readiness and select DCEP reply channels | `datachannel.blood`, `native/sctp.c`, `session.blood`, `transport.blood` |
| develop | `e2bbd2656b48be5832c113a57c42421d1d420118` test(rtc): exercise channel selection, handshake loss and data shutdown | `probe.blood`, `scripts/browser-ipv4.mjs`, `scripts/sctp_test.c`, `scripts/video-test.sh`, `session_tests.blood`, `transport_tests.blood` |
| develop | `f5c401dab37cfa59f5a230d8063d6ca156ac7de0` docs(rtc): explain reply selection and record scope 0015 verification | `README.md`, `docs/scope/0015-pembukaan-dan-pemilihan-kanal.md`, `development-report.md`, `resume-report.md`, `docs/specs/0015-pembukaan-dan-pemilihan-kanal.md` |
| review | `43169b4dd2c1d04d17e2cac259d57126f2320e79` docs(rtc): record independent DataChannel review | `review-report.md` |
| test | `e33bca73b1d732c60a9d247d8d62bdbb3e81ba74` docs(rtc): record channel acceptance and receiver regressions | `test-report.md` |
| finalize | `ce1c116d8eca15115c5cec4e1fbdb883e18d0fb4` docs(rtc): accept scope 0015 channel opening and selection | `docs/scope/0015-pembukaan-dan-pemilihan-kanal.md`, `docs/scope/index.md`, `docs/specs/0015-pembukaan-dan-pemilihan-kanal.md`, `docs/specs/index.md` |
