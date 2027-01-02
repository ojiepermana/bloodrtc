# Hasil 0017 · Pemulihan dan urutan pesan

[Scope 0017](../0017-pemulihan-dan-urutan-pesan.md) selesai pada tingkat Beta. [Aplikasi](../../panduan-rtc.md#pemulihan-dan-urutan-pesan) tetap menjalankan `poll` untuk mengirim dan menerima konfirmasi. Urutan berlaku per kanal selama asosiasi hidup. Penutupan dapat membatalkan pesan yang masih tertunda.

| Kriteria | Hasil pengujian |
| --- | --- |
| AC-1 | Satu pengiriman ulang cepat memulihkan 80 KiB. Penanda diterima setelah isi utuh. |
| AC-2 | Satu TSN penjajakan saat ruang nol. Setelah pembacaan 256 KiB, SACK membuka jendela dan pesan berikutnya tiba. |
| AC-3 | Dua input berurutan tiba sebelum mouse yang tertunda. Duplikat dan perputaran nomor tidak menggandakan pesan. |
| AC-4 | FORWARD-TSN mempertahankan pesan utuh pada aliran yang sama maupun aliran lain. Rakitan terputus dibuang. |
| AC-5 | Penarikan SACK memulihkan beban tepat sekali. Kanal interaktif segera mengirim konfirmasi. |

## Bukti dan batas pengujian

[Rancangan diadopsi](resume-report.md). Metadata Codex mengonfirmasi Astra 6.3 medium sebagai pemimpin dan penulis tes, serta Sol 6.2 high sebagai Developer. [Verifikasi pemimpin](development-report.md) memakai dua asosiasi SCTP dan dua sesi Blood lokal. Reviewer Terra 6.1 high menemukan [BUG-001](bugs/BUG-001.md). Debugger dan Developer baru, keduanya Sol 6.2 high, memperbaiki dan memeriksa ulang kasus itu dalam satu percobaan. [Reviewer baru Terra 6.1 high](review-report.md) menyetujui seluruh perubahan sampai `383e35a`.

[Tester Sol 6.2 medium](test-report.md) menguji `855c61e` pada sidik sumber `fc69bf4f10d6bd4f1e17c5e141a746b85c8cf222f8b7e62f28d17bacb96594a1`. Pemimpin menjalankan 38 skenario Chromium 161.0.8219.4 pada sumber yang sama dengan ID `566c211b-008d-46fb-a4d2-ea2d5da72dde`. Semua lulus. Bukti terbatas pada macOS arm64 dan IPv4 lokal di satu komputer. Kehilangan fragmen direkayasa pada jalur uji. Lint masih memberi saran lama tentang ukuran VideoFrame.

## Integrasi

Repositori rtc, main, tugas recovery. Pengguna mengizinkan push langsung ke origin/main tanpa PR. Tidak ada migrasi. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, jalankan kembali tes dan perbarui graf secara inkremental. Commit penutup memuat laporan ini dan graf.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `71b2c537f0c069ca0511ab834f28dc79290b8676` feat(rtc): recover SCTP data and order delivery per stream | `native/sctp.c`, `session.blood`, `transport.blood` |
| develop | `ce15dd0ec9e32a84cfbac822e85fc4a7983db85a` test(rtc): exercise SCTP loss, window recovery and independent streams | `scripts/sctp_test.c`, `scripts/video-test.sh` |
| develop | `3d6eb9d19e64640ed9ae6333cb433895443b3cdb` docs(rtc): document message recovery and scope 0017 verification | `README.md`, `docs/scope/0017-pemulihan-dan-urutan-pesan.md`, `development-report.md`, `resume-report.md`, `docs/specs/0017-pemulihan-dan-urutan-pesan.md` |
| develop | `383e35ac0fc066fd3618a88fcf8e4ccc5d0b6e84` fix(rtc): deliver retained records after skipping an earlier stream sequence | `bugs/BUG-001.md`, `development-report.md`, `native/sctp.c`, `scripts/sctp_test.c` |
| review | `855c61ef5de6efa5c7c05dc5399f5adeee1ef89e` docs(rtc): record independent recovery review and regression verdict | `review-report.md` |
| test | `3e61faa569c1e32fe609bc3e40777ad54b544dce` docs(rtc): record recovery acceptance and local interoperability tests | `test-report.md` |
| finalize | `15819c1db345515a7eab46c57492fa2aff38e154` docs(rtc): accept scope 0017 message recovery and ordering | `docs/scope/0017-pemulihan-dan-urutan-pesan.md`, `docs/scope/index.md`, `docs/specs/0017-pemulihan-dan-urutan-pesan.md`, `docs/specs/index.md` |
