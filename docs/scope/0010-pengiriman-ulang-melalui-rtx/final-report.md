# Hasil 0010 · Pengiriman ulang melalui RTX

[Scope 0010](../0010-pengiriman-ulang-melalui-rtx.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0010-pengiriman-ulang-melalui-rtx.md) diterima. [Panduan aplikasi](../../panduan-rtc.md#memulihkan-paket-video-dengan-rtx) menjelaskan negosiasi, pemulihan dan hitungan sukses.

| Kriteria | Bukti penerimaan |
| --- | --- |
| AC-1 | PT 109 berpasangan dengan video 108. Saat apt tidak cocok, PLI tetap mencapai aplikasi. |
| AC-2 | Peer membuka SRTP dan membaca OSN 65535, 0, 1 dengan TWCC baru. Tanpa TWCC, OSN 513 terbaca sesudah header biasa dan sesudah ekstensi playout delay. |
| AC-3 | Pada RTT 20 ms, duplikat lolos mulai 13 ms. Paket berumur 2000 ms masih berlaku. Pada 2001 ms atau setelah slot tertimpa, pemulihan meminta keyframe. Pembatas anggaran tidak memicu permintaan palsu. |
| AC-4 | Setelah UDP gagal, nomor proteksi maju. Hanya percobaan yang berhasil mengurangi anggaran dan menambah statistik serta sampel TWCC. |

## Pelaksanaan

Astra 6.3 memimpin dan menulis tes setelah [mengadopsi rancangan](resume-report.md). Developer Sol 6.2 high mengerjakan kode produksi sebagai tugas terkoordinasi. [Verifikasi](development-report.md) meliputi peer IPv4 dan regresi Chromium. [Ulasan](review-report.md) Terra 6.1 high meminta tambahan cakupan tanpa TWCC. Developer Sol 6.2 medium memeriksa tes tambahan dan peninjau Terra baru menyetujui c2cd295. [Penguji](test-report.md) Sol 6.2 medium menjalankan pemeriksaan pada f633113 dengan kode yang sama. Metadata Codex mengonfirmasi model dan tingkat penalaran.

## Batas dan pemulihan

Uji LAN menggunakan satu komputer. Penerima terisolasi membuka paket RTX. Sinyal kepadatan diuji dengan nilai terkendali sambil menunggu pengaturan laju video 0011 dan estimator 0012. Sesi menyimpan hingga 2048 paket asli yang berhasil terkirim dan 4096 sampel TWCC.

Tidak ada migrasi, push, PR atau penggabungan. Untuk membatalkan, buat revert commit 0010 dari terbaru ke terlama, lalu jalankan pemeriksaan Blood dan uji penerima serta perbarui graf.

## Commit lokal

Repositori rtc, cabang main, tugas rtx, basis `43f27f078aea934dec3a895cc00af459f9814d30`. Tabel memakai nama berkas relatif terhadap folder laporan untuk dokumen bukti. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `5add18e5e47ab5efdf8ab1f22ec86073630e6317` | develop | feat(rtc): repair negotiated video loss with bounded SRTP retransmissions | `media.blood`, `native/transport.c`, `rtx.blood`, `session.blood`, `transport.blood`, `video.blood` |
| `ea30c2e30c32f2488c4502f0afb50b2ab9a136df` | develop | test(rtc): verify RTX recovery, send limits and UDP accounting | `rtx_tests.blood`, `scripts/video-test.sh` |
| `e63122f3fe5c477b162d29518471af0d1cb9a319` | develop | docs(rtc): explain automatic repair and record IPv4 verification | `README.md`, `scope 0010`, `development-report.md`, `resume-report.md` |
| `3be7cb7e56599bd75486e948815f3745617e31de` | review | docs(rtc): record missing receiver coverage without TWCC | `review-report.md` |
| `c2cd295eda3ca2c58fb53256d80cc1b2e7dad222` | develop | test(rtc): open RTX with bare RTP and playout delay alone | `development-report.md`, `scripts/video-test.sh` |
| `f6331133e17a34f15e8511a519f3b9f2dea48103` | review | docs(rtc): approve receiver coverage without TWCC | `review-report.md` |
| `f66f9ae99fb1310b00238cf357933783b854a987` | test | docs(rtc): record independent RTX and Main10 acceptance results | `test-report.md` |
| `511a65009915dd6a212c16ea112e8ce6bce8cca6` | finalize | docs(rtc): accept scope 0010 video retransmissions | `scope 0010`, `docs/scope/index.md`, `spec 0010`, `docs/specs/index.md` |
