# Hasil 0012 · Estimasi bandwidth dan batas bitrate

[Scope 0012](../0012-estimasi-bandwidth-dan-batas-bitrate.md) selesai pada tingkat Beta. [Panduan encoder](../../panduan-rtc.md#menyesuaikan-bitrate-encoder) menjelaskan batas, callback dan statistik.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Sesi menerapkan pasangan batas sekaligus. Statistik sudah berisi target baru ketika aplikasi menerima callback. |
| AC-2 | RTT ICE 8 ms menaikkan target 4 ke 12 Mbps sebelum Connected. Batas 6 Mbps dan frame 2.049 paket menurunkan target ke 6 lalu 4,5 Mbps. Video tanpa TWCC tetap sampai. |
| AC-3 | Tiga paket video dan tiga RTX mengakui 198 byte sekali. Laporan cacat, koreksi kehilangan, perputaran waktu dan pemakaian ulang nomor diuji terpisah. |
| AC-4 | Jejak 700 paket memperlihatkan kenaikan target, penurunan saat antrean bertambah dan kenaikan setelah pemulihan. Kehilangan yang dilaporkan peer menurunkan target dan laju pengiriman. |

## Bukti pelaksanaan

Leader Astra 6.3 medium [mengadopsi rancangan](resume-report.md), menulis tes dan menjalankan verifikasi. Astra 6.3 high mengerjakan [implementasi terkoordinasi](development-report.md). Sol 6.2 high dan Terra 6.1 high menemukan dua kondisi pada [BUG-001](bugs/BUG-001.md). Sol 6.2 high lalu xhigh memperbaikinya dalam dua percobaan. Developer memeriksa ulang setiap reproduksi. Terra 6.1 high melakukan [ulasan independen](review-report.md) terhadap seluruh perubahan sejak `ebf923b`. Sol 6.2 medium menjalankan [uji penerimaan](test-report.md) di `e140455`. Seluruh 105 tes Blood, 12 tes penerima, 5 tes transport, pembanding C dan 30 skenario Chromium lulus. Lint menyisakan saran lama tentang ukuran VideoFrame. Metadata sesi Codex mengonfirmasi model serta tingkat penalaran.

## Batas dan pemulihan

Pengujian memakai UDP IPv4, loopback dan alamat LAN pada satu komputer. Waktu dan kehilangan dikendalikan dalam uji estimator. Angka di atas menunjukkan respons terhadap jejak tertentu. Koefisien pengendali Blood dapat berbeda dari implementasi C. TWCC hanya membawa nomor 16 bit dan acuan waktu, sehingga laporan yang terlihat sama di dua generasi tidak selalu bisa dibedakan. Pengirim dapat melewatkan sampel yang ambigu.

Tidak ada migrasi, PR atau penggabungan. Publikasi langsung ke main mengikuti persetujuan pengguna. Untuk membatalkan, balikkan commit 0012 dari terbaru ke terlama, jalankan kembali tes Blood, penerima, transport, Chromium dan perbarui graf inkremental.

## Commit lokal

Repositori rtc, cabang main, tugas bwe, basis `ebf923bee45f27b4f8e5d0fd3774a3bc0e3a4319`. Tabel memakai nama berkas relatif terhadap folder laporan untuk dokumen bukti. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `fd0cd7cdfa3e8560ceb56aed37a9d945e7d2c66f` | develop | feat(rtc): adapt video bitrate to verified RTT and TWCC delivery | `bitrate.blood`, `bwe.blood`, `ice.blood`, `media.blood`, `pacer.blood`, `pacer_tests.blood`, `probe.blood`, `rtx.blood`, `sdp.blood`, `session.blood`, `session_tests.blood`, `twcc.blood`, `video.blood` |
| `e297b8102768e1fbada199f33caab1d2d8338009` | develop | test(rtc): replay network traces and verify bitrate feedback over IPv4 | `bwe_tests.blood`, `scripts/video-test.sh` |
| `cb0a07b99ba8ff84a70cb316522048e60df63954` | develop | docs(rtc): explain bitrate limits and record IPv4 verification | `README.md`, `scope 0012`, `development-report.md`, `resume-report.md` |
| `0edd6f9c72354785d54ffc47e80f2f569689ff47` | review | docs(rtc): record stale TWCC feedback finding | `review-report.md` |
| `d988781bf0444cb6cdf694e52d409b1544623b62` | develop | fix(rtc): reject stale reports after transport number reuse | `bwe_tests.blood`, `bugs/BUG-001.md`, `development-report.md`, `twcc.blood` |
| `7cf193c06add7475340a4485e72e16d3f59ca615` | review | docs(rtc): record TWCC ambiguity without a prior reference | `review-report.md` |
| `59e75cadc4649d2f50dcc868203b687884b13a6c` | develop | fix(rtc): establish a feedback time floor for reused TWCC numbers | `bwe.blood`, `bwe_tests.blood`, `bugs/BUG-001.md`, `development-report.md`, `twcc.blood` |
| `e140455cf1b27808f898d427c8b198bd5781919d` | review | docs(rtc): approve bitrate adaptation after TWCC regression checks | `review-report.md` |
| `b32b66302b7530b83914bce2dc88aca47744487a` | test | docs(rtc): record independent bandwidth acceptance results | `test-report.md` |
| `df23bedab70bc626a681b1fa0e9cae97f73c5519` | finalize | docs(rtc): accept scope 0012 bandwidth estimation and limits | `scope 0012`, `docs/scope/index.md`, `spec 0012`, `docs/specs/index.md` |
