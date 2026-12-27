# Verifikasi 0013 · Pengiriman Opus

Tugas opus pada main, basis `239898a`. Metadata sesi Codex mengonfirmasi Developer Astra 6.3 high untuk implementasi terkoordinasi dan Leader Astra 6.3 medium untuk pengujian serta verifikasi. [Kontrak](../../specs/0013-pengiriman-opus.md) mengikuti jalur IPv4 yang sudah dipakai video.

| Kriteria | Bukti pada sesi berjalan |
| --- | --- |
| AC-1 | [Tes negosiasi](../../../audio_tests.blood) memilih PT 113 dari dua pemetaan yang tersedia. Pada PT 111, tawaran tanpa parameter memberi petunjuk stereo mati walaupun jawaban memuat nilai default. Kedua petunjuk stereo bernilai 1 mengaktifkannya secara terpisah. [Penerima](../../../scripts/video-test.sh) membuka H.264 PT 96 ketika audio absen, PCMU, sendonly atau inactive. Empat kiriman audio itu menghasilkan Disabled. |
| AC-2 | [Tes batas](../../../audio_tests.blood) membaca 23 dan 1.222 byte untuk muatan 1 dan 1.200 byte. Paket kosong dan 1.201 byte menghasilkan InvalidAudio dan TooLarge. Panggilan sah ke 65 menghasilkan QueueFull. Semua 64 timestamp awal tetap berurutan. [Tes transport](../../../transport_tests.blood) memeriksa NotReady sebelum Connected. |
| AC-3 | [Peer SRTP](../../../scripts/video-test.sh) membuka dua datagram 25 byte saat kredit video tetap −500 dan satu paket video masih menunggu. PT 111, SSRC audio, urutan 65.535 lalu 0, marker pertama, timestamp 48.000 dan 48.960 serta isi F8 FF FE cocok setelah buffer asal diubah. Riwayat RTX tetap kosong. Setelah 5 ms video sampai dengan nomor semula. |
| AC-4 | Saat sendto pertama menghasilkan EAGAIN, peer hanya membuka paket kedua dengan marker. Laporan SRTCP mencatat satu paket, tiga oktet dan waktu 48.960. Statistik mencatat satu datagram dan 25 byte. Seluruh 64 slot dapat diisi lagi. Perubahan versi atau penonaktifan dalam [tes antrean](../../../audio_tests.blood) membuang slot tanpa mengubah nomor atau membuat laporan. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (109/109), `scripts/video-test.sh --main10` (14/14), `.blood/transport_test` (5/5) dan pembanding C `test_sdp` lulus. Lint masih memberi saran lama tentang ukuran VideoFrame. Buffer pembaca pengujian diperbesar dari 512 ke 1.500 byte agar datagram terpanjang terbaca utuh. Tes stereo memeriksa kedua parameter tanpa mensyaratkan urutan ketika tawaran hanya memuat satu petunjuk. [BUG-001](bugs/BUG-001.md) membahas kehilangan saat sumber mulai.

`node scripts/browser-ipv4.mjs` keluar 0 untuk seluruh 30 skenario Chromium 161.0.8219.4, ID e3390bc9-5105-40bd-bc1b-119aed638f9f. Pada wire/bundle dan wire/activeBundle, hasil masing-masing memuat `audio=50 reports=audio/video`, `pixels=AB`, `decoded=2` dan satu input. Pemeriksaan SHA-256 atas 35 berkas sumber dan skrip cocok. Tidak ada kriteria yang terblokir.
