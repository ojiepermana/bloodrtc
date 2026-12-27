# Hasil 0022 · Pengiriman serentak saat jaringan sibuk

[Scope](../0022-pengiriman-serentak-saat-jaringan-sibuk.md) selesai. [Kontrak](../../specs/0022-pengiriman-serentak-saat-jaringan-sibuk.md) diterima setelah AC-1 sampai AC-4 lulus. Pekerja dapat memasok video, Opus dan pesan sambil membaca statistik dan mengubah batas. Pemilik menyimpan datagram DTLS yang tertahan, membatasi giliran dan tetap memeriksa penghentian serta izin.

## Bukti dan batas penggunaan

[Rancangan](resume-report.md) diadopsi. Developer Astra 6.3 high mengerjakan kode produksi, Leader Astra menulis tes dan menjalankan [verifikasi](development-report.md). [Reviewer Sol 6.2 high](review-report.md) meninjau abf0ae6..3ac469f. [Tester Sol 6.2 medium](test-report.md) menguji e9acdbf pada sumber yang sama. Metadata host mengonfirmasi tiga subagen terpisah.

Seluruh 136 tes Blood, 14 tes sesi, 23 tes penerima dan empat skenario Chromium lulus. Uji beban menggunakan peer lokal dan simulasi hambatan soket. Pengulangan dengan dua penutup eksternal dan antrean penuh lulus di salinan terisolasi. Kasus tambahan ini belum masuk rangkaian standar. Pemeriksaan lint keluar 1 karena ekspor publik yang belum dipanggil oleh program contoh. Delapan ekspor baru tercakup tes.

Terus jalankan poll selama pekerja menunggu. Di callback gunakan sesi yang dipinjam. Pengakuan penerimaan antrean belum menjamin pesan sampai ke peer. Untuk kembali ke pola pemilik tunggal, hentikan pekerja dan gunakan fungsi sesi langsung. Untuk membatalkan perubahan repositori, balikkan commit scope dari akhir, uji kembali dan perbarui graf.

## Integrasi rtc

Tugas fairness di main menggunakan push langsung ke origin/main. Tidak ada PR atau merge. Commit penutup memuat laporan dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `b6764a0ae97732fe0e883e7f355b611988c665f2` feat(rtc): serialize worker submissions and bound busy transport turns | `datachannel.blood`, `media.blood`, `native/sctp.c`, `native/transport.c`, `pacer.blood`, `producer.blood`, `session.blood`, `transport.blood` |
| develop | `2d8bceeb1914b1ea6252b446098a8c71f92fc0aa` test(rtc): exercise concurrent publication, stalled lanes and busy shutdown | `mixed_tests.blood`, `scripts/session-test.sh`, `scripts/video-test.sh` |
| develop | `3ac469f2ea33c02ced8c87e30cbe34e4fefb131e` docs(rtc): explain producer ownership and record mixed session verification | `CHANGELOG.md`, `README.md`, `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk.md`, `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk/development-report.md`, `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk/resume-report.md` |
| review | `e9acdbf3ac617b2400c7e7a0d699793816446f1d` docs(rtc): record independent review and isolate external close evidence | `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk/development-report.md`, `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk/review-report.md` |
| test | `68f5e943b19dfb5a32d6fbbfaddf47aabba9c3b8` docs(rtc): record mixed transport acceptance and regression tests | `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk/test-report.md` |
| finalize | `0907a395bdd39412770a3c21c2f78c54353c5801` docs(rtc): accept concurrent delivery under socket pressure | `docs/scope/0022-pengiriman-serentak-saat-jaringan-sibuk.md`, `docs/scope/index.md`, `docs/specs/0022-pengiriman-serentak-saat-jaringan-sibuk.md`, `docs/specs/index.md` |
