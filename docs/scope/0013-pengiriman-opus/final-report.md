# Hasil 0013 · Pengiriman Opus

[Scope 0013](../0013-pengiriman-opus.md) selesai pada tingkat Beta. [Panduan aplikasi](../../panduan-rtc.md#mengirim-opus) menjelaskan cara memakai pilihan stereo, timestamp, antrean dan statistik pengiriman.

| Kriteria | Hasil |
| --- | --- |
| AC-1 | SDP memisahkan izin kirim dari petunjuk stereo. Peer menerima video tanpa audio, dengan codec lain, atau saat arahnya sendonly atau inactive. |
| AC-2 | Antrean menerima 1 sampai 1.200 byte per paket. Paket ke 65 ditolak tanpa mengubah urutan 64 paket pertama. |
| AC-3 | Peer membuka Opus PT 111 pada 48.000 dan 48.960 saat kredit video −500. Setelah kredit pulih, paket video pertama sampai dengan nomor semula. |
| AC-4 | Setelah EAGAIN pada kiriman pertama, hanya paket kedua sampai. Seluruh slot tersedia lagi. Statistik mencatat 25 byte dan laporan RTCP mencatat tiga oktet muatan. |

## Bukti dan batas pengujian

Leader Astra 6.3 medium [mengadopsi rancangan](resume-report.md), menulis tes dan menjalankan verifikasi. Developer Astra 6.3 high mengerjakan [implementasi terkoordinasi](development-report.md). Debugger Sol 6.2 high memastikan pembatasan nomor awal mencegah [kegagalan sinkronisasi awal](bugs/BUG-001.md) pada reproduksi yang diuji. Subagen Sol 6.2 high yang berbeda [menyetujui perubahan dengan satu catatan kecil](review-report.md). Penguji Sol 6.2 medium menjalankan [uji penerimaan](test-report.md) pada `a15169f`. Model dan tingkat penalaran dikonfirmasi lewat metadata sesi.

Seluruh 109 tes Blood, 14 tes penerima, lima tes transport, pembanding SDP dan 30 skenario Chromium lulus. Lint menyisakan saran lama tentang ukuran VideoFrame. Uji memakai IPv4 lokal dan LAN pada satu komputer. Tes memeriksa paket Opus dan laporan penerima, tanpa menilai kualitas suara. Uji ENETUNREACH dan EBADF memakai salinan sementara. Regresi EAGAIN tersimpan di repositori.

## Publikasi dan pemulihan

Publikasi langsung ke main mengikuti persetujuan pengguna. Tidak ada migrasi, PR atau penggabungan. Untuk membatalkan perubahan, balikkan commit scope 0013 dari terbaru ke terlama, ulangi pengujian pada laporan penerimaan dan perbarui graf secara inkremental.

## Commit lokal

Repositori rtc, cabang main, tugas opus, basis `239898abd2fa67b374775f91c674a53bcfe30a4d`. Tabel memakai nama berkas relatif terhadap folder laporan untuk dokumen bukti. Commit penutup memuat laporan ini dan graf inkremental.

| Commit | Tahap | Judul | Berkas |
| --- | --- | --- | --- |
| `f321280d3bb5ca1f49bb4da9781ce8d149d9d44d` | develop | feat(rtc): prioritize negotiated Opus and account for successful UDP sends | `media.blood`, `rtx.blood`, `sdp.blood`, `sdp_media.blood`, `session.blood`, `transport.blood` |
| `5d27c15221f635d865d401699d62b18b5ffe5977` | develop | test(rtc): open Opus across rollover, congestion and initial loss | `audio_tests.blood`, `bugs/BUG-001.md`, `scripts/video-test.sh`, `transport_tests.blood` |
| `bcf09fa0b49483976aa6ca45240f86ca8c7d0738` | develop | docs(rtc): describe Opus submission and verify the IPv4 session | `README.md`, `scope 0013`, `development-report.md`, `resume-report.md`, `spec 0013` |
| `a15169f442f741f5b24bf94d7dbd7a375032f8b6` | review | docs(rtc): record independent Opus review and UDP error checks | `review-report.md` |
| `716bfbaf1a370791940c9f242fef47f76446b79f` | test | docs(rtc): record independent Opus acceptance results | `test-report.md` |
| `40b38f554b1babdd7a1985ba1a423927cba4d774` | finalize | docs(rtc): accept scope 0013 Opus delivery | `scope 0013`, `docs/scope/index.md`, `spec 0013`, `docs/specs/index.md` |
