# Scope Streamly RTC

**Tahap 2, cakupan rilis pertama.** Streamly RTC adalah pustaka Blood untuk pengembang aplikasi desktop. Aplikasi Anda memasok video dan audio yang sudah dikodekan. Mesin mengirim media ke satu browser dan membawa pesan dua arah untuk kendali desktop.

**Batas rilis.** Seluruh kemampuan publik TailRTC pada acuan `1ee59df1` masuk satu rilis. Kesetaraan dinilai dari perilaku yang dialami aplikasi dan peer, yaitu pihak di ujung lain koneksi. API mengikuti Blood. Bentuk fungsi, nomor kesalahan, susunan struktur dan kompatibilitas biner C (ABI) tidak menjadi target.

**Build approach:** Tracer Bullet (mulai dari satu sesi IPv4 yang menampilkan video dan mengembalikan input, lalu perluas jalur yang sama).

**Workflow:** Beta (verifikasi dan pengujian tiap fitur). Fitur bertanda GA mendapat ulasan independen dan dokumentasi tambahan untuk memeriksa identitas peer, batas akses atau kemandirian paket.

## Apa yang masuk rilis pertama

| Area | Cakupan | Batas tanggung jawab |
|---|---|---|
| Sesi | Penjawab SDP, satu transport UDP, identitas peer, pemberitahuan, statistik dan penutupan | Aplikasi membawa SDP lewat jalur signaling yang dipercaya. |
| Media | Kirim H.264, H.265 termasuk Main10, Opus, jam bersama, perbaikan kehilangan dan adaptasi bitrate | Aplikasi menangkap layar dan suara serta mengendalikan encoder. |
| Data | DataChannel dua arah untuk teks dan biner | Aplikasi menafsirkan input dan mengizinkan tindakan pada desktop. |
| Jaringan | Loopback dan LAN langsung, IPv4, IPv6, migrasi alamat dan filter Tailscale opsional | Aplikasi dan sistem menyediakan alamat serta akses jaringan. |
| Kompatibilitas | Pengirim macOS, Linux dan Windows. Penerima Chrome, Firefox dan Safari desktop sesuai ketersediaan | Target ini memerlukan sesi browser nyata. Hasil pengujian acuan belum membuktikannya. |

## Urutan scope

Scope 0001 sampai 0026 mencakup **satu demo yang sudah ada dan 25 fitur baru dalam sembilan fase**. Fase menunjukkan urutan perluasan kemampuan dalam satu rilis. IPv4 adalah titik awal. Dukungan IPv6, migrasi dan filter Tailscale tetap bagian dari rilis pertama.

**Lanjutan macOS, 0027 sampai 0039.** [Plan 07](../plan/07-receiver-native-macos.md) menambahkan Receiver native dalam Blood. Mulai dari [0027](0027-workspace-streamly-rtc-dan-host.md). Sasaran pertama adalah [sesi desktop tanpa Python](0033-sesi-desktop-macos-tanpa-python.md). Linux dan Windows tetap ditunda.

Setiap judul membuka scope dan daftar tahapannya. [Sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4/test-report.md), [jawaban SDP](0003-jawaban-sdp-untuk-beberapa-bagian-media/test-report.md), [persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice/test-report.md), [proteksi transport](0005-identitas-peer-dan-proteksi-transport/test-report.md), [penutupan sesi](0006-penutupan-dan-kegagalan-sesi/test-report.md), [pengiriman H.264](0007-pengiriman-h264/test-report.md), [pengiriman H.265](0008-pengiriman-h265-dan-main10/test-report.md), [laporan RTCP](0009-laporan-rtcp-dan-permintaan-keyframe/test-report.md), [pengiriman ulang RTX](0010-pengiriman-ulang-melalui-rtx/test-report.md), [pengaturan laju video](0011-antrean-dan-pengaturan-laju-video/test-report.md), [estimasi bandwidth](0012-estimasi-bandwidth-dan-batas-bitrate/test-report.md), [pengiriman Opus](0013-pengiriman-opus/test-report.md), [jam media](0014-jam-media-dan-jeda-pemutaran/test-report.md), [pembukaan kanal](0015-pembukaan-dan-pemilihan-kanal/test-report.md), [pesan teks dan biner](0016-pesan-teks-dan-biner/test-report.md), [pemulihan pesan](0017-pemulihan-dan-urutan-pesan/test-report.md), [IPv6 serta IPv4](0018-ipv6-dan-operasi-dua-keluarga-alamat/test-report.md), [migrasi alamat peer](0019-migrasi-alamat-peer/test-report.md), [pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale/test-report.md), [renegosiasi](0021-renegosiasi-dalam-sesi-aktif/test-report.md), [pengiriman serentak](0022-pengiriman-serentak-saat-jaringan-sibuk/test-report.md) dan [statistik sesi](0023-statistik-sesi-untuk-aplikasi/test-report.md) sudah lulus verifikasi, ulasan independen dan pengujian lokal. Kedua puluh dua [spesifikasi](../specs/index.md) berstatus `Accepted`. Untuk **0024 sampai 0026**, tahap `/architect` sudah dicentang. Spesifikasi [0025](0025-interoperabilitas-browser-desktop/final-report.md) berstatus `In Progress` dengan hasil macOS. Spesifikasi 0024 masih berstatus `Proposed`. [Pengukuran sesi 0026](0026-pengukuran-kinerja-sesi/final-report.md) berstatus `Accepted` untuk satu sesi macOS. Linux dan Windows ditunda.

Demo **0001** sudah ada sebelum alur ini digunakan. Keempat tahapnya masih kosong dan hanya berlaku untuk pengembangan lanjutan.

| ID | Scope | Fase | Status |
|---|---|---|---|
| 0001 | [Demo header RTP dan jeda pemutaran](0001-demo-header-rtp-dan-jeda-pemutaran.md) | Dasar | existing |
| 0002 | [Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) | 1. Sesi pertama | done |
| 0003 | [Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) | 2. Kendali sesi | done |
| 0004 | [Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) | 2. Kendali sesi | done |
| 0005 | [Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) | 2. Kendali sesi | done |
| 0006 | [Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) | 2. Kendali sesi | done |
| 0007 | [Pengiriman H.264](0007-pengiriman-h264.md) | 3. Video | done |
| 0008 | [Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) | 3. Video | done |
| 0009 | [Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) | 4. Pemulihan video | done |
| 0010 | [Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) | 4. Pemulihan video | done |
| 0011 | [Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) | 4. Pemulihan video | done |
| 0012 | [Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) | 4. Pemulihan video | done |
| 0013 | [Pengiriman Opus](0013-pengiriman-opus.md) | 5. Audio | done |
| 0014 | [Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) | 5. Audio | done |
| 0015 | [Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) | 6. Pesan | done |
| 0016 | [Pesan teks dan biner](0016-pesan-teks-dan-biner.md) | 6. Pesan | done |
| 0017 | [Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) | 6. Pesan | done |
| 0018 | [IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) | 7. Jaringan | done |
| 0019 | [Migrasi alamat peer](0019-migrasi-alamat-peer.md) | 7. Jaringan | done |
| 0020 | [Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) | 7. Jaringan | done |
| 0021 | [Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) | 8. Sesi terpadu | done |
| 0022 | [Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) | 8. Sesi terpadu | done |
| 0023 | [Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md) | 8. Sesi terpadu | done |
| 0024 | [Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md) | 9. Kompatibilitas | in-progress |
| 0025 | [Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md) | 9. Kompatibilitas | in-progress |
| 0026 | [Pengukuran kinerja sesi](0026-pengukuran-kinerja-sesi.md) | 9. Kompatibilitas | done |
| 0027 | [Workspace Streamly RTC dan Host](0027-workspace-streamly-rtc-dan-host.md) | 10. Sesi penerima IPv4 | done |
| 0028 | [Tawaran SDP dan jawaban Receiver](0028-tawaran-sdp-dan-jawaban-receiver.md) | 10. Sesi penerima IPv4 | done |
| 0029 | [Koneksi IPv4 terlindungi untuk Receiver](0029-koneksi-ipv4-terlindungi-untuk-receiver.md) | 10. Sesi penerima IPv4 | done |
| 0030 | [Kanal input dibuka oleh Viewer](0030-kanal-input-dibuka-oleh-viewer.md) | 10. Sesi penerima IPv4 | done |
| 0031 | [Frame H.264 dari paket SRTP](0031-frame-h264-dari-paket-srtp.md) | 10. Sesi penerima IPv4 | done |
| 0032 | [Viewer macOS menampilkan video dan input](0032-viewer-macos-menampilkan-video-dan-input.md) | 11. Desktop macOS | done |
| 0033 | [Sesi desktop macOS tanpa Python](0033-sesi-desktop-macos-tanpa-python.md) | 11. Desktop macOS | done |
| 0034 | [Antrean penerima dengan batas waktu](0034-antrean-penerima-dengan-batas-waktu.md) | 12. Pemulihan video | done |
| 0035 | [Laporan RTCP dan pemulihan gambar](0035-laporan-rtcp-dan-pemulihan-gambar.md) | 12. Pemulihan video | done |
| 0036 | [Pemulihan paket NACK dan RTX](0036-pemulihan-paket-nack-dan-rtx.md) | 12. Pemulihan video | done |
| 0037 | [Statistik dan pengukuran Receiver Blood](0037-statistik-dan-pengukuran-receiver-blood.md) | 13. Validasi dan pemisahan | done |
| 0038 | [Validasi desktop native 1080p60](0038-validasi-desktop-native-1080p60.md) | 13. Validasi dan pemisahan | done |
| 0039 | [Uji pemisahan RTC, Host dan Viewer](0039-uji-pemisahan-rtc-host-dan-viewer.md) | 13. Validasi dan pemisahan | done |

## Pengembangan aplikasi setelah rilis pertama

[0040. Bitrate adaptif Host macOS](0040-bitrate-adaptif-host-macos.md) · in-progress · Umpan balik jaringan, target encoder dan pengukuran laju kirim.

## Ringkasan per area

**[Sesi dan transport](0001-demo-header-rtp-dan-jeda-pemutaran.md)** · 0001 sampai 0006 · 1 existing, 5 done

Plan 01 memisahkan demo dari mesin sesi. Plan 02 dan 06 menunjukkan bahwa jawaban SDP, alamat aktif, koneksi terlindungi dan kesiapan kanal terjadi pada waktu berbeda. Karena itu jalur pertama mencakup satu sesi nyata sampai penutupan. Fase kedua memperluas kondisi yang ditangani jalur tersebut.

**[Media dan umpan balik](0007-pengiriman-h264.md)** · 0007 sampai 0014 · 8 done

Plan 03 menunjukkan bahwa pilihan saat negosiasi mengubah jumlah paket, beban antrean dan cara memperbaiki kehilangan. Urutannya mengikuti satu frame dari aplikasi sampai penerima, lalu menambahkan audio yang berbagi jam dan jaringan dengan video.

**[DataChannel](0015-pembukaan-dan-pemilihan-kanal.md)** · 0015 sampai 0017 · 3 done

Plan 04 membedakan saat pesan diterima antrean, diserahkan ke transport dan dikonfirmasi peer. Ketiganya penting saat input singkat bersaing dengan satu pesan besar. Plan 06 juga mencatat bahwa contoh internal belum membuktikan semua jalur publik, terutama pengiriman biner.

**[Jangkauan jaringan](0018-ipv6-dan-operasi-dua-keluarga-alamat.md)** · 0018 sampai 0020 · 3 done

Plan 02 dan 05 membedakan alamat yang diumumkan, alamat yang sedang diperiksa dan tujuan pengiriman aktual. Dukungan IPv4 pada fase pertama menjadi dasar untuk membandingkan perpindahan jalur dan kebijakan alamat pada fase ini.

**[Integrasi dan kompatibilitas](0021-renegosiasi-dalam-sesi-aktif.md)** · 0021 sampai 0026 · 4 done, 2 in-progress

Plan 05 dan 06 menunjukkan celah antara pengujian komponen dan pemakaian nyata. Misalnya, pengujian audio hanya memperlihatkan pertukaran pesan sebelum renegosiasi. Kemampuan bertukar pesan sesudah perubahan itu juga masuk target rilis.

**[Receiver native dan monorepo macOS](../plan/07-receiver-native-macos.md)** · 0027 sampai 0039 · 13 done

| Fase | Scope | Bukti utama |
|---|---|---|
| 10. Sesi penerima IPv4 | [0027](0027-workspace-streamly-rtc-dan-host.md) sampai [0031](0031-frame-h264-dari-paket-srtp.md) | Host dan Viewer Blood bertukar input dan frame H.264 terlindungi. |
| 11. Desktop macOS | [0032](0032-viewer-macos-menampilkan-video-dan-input.md) dan [0033](0033-sesi-desktop-macos-tanpa-python.md) | Pilihan di Viewer mengubah jendela Host dan tampak kembali melalui video tanpa Python. |
| 12. Pemulihan video | [0034](0034-antrean-penerima-dengan-batas-waktu.md) sampai [0036](0036-pemulihan-paket-nack-dan-rtx.md) | Paket terlambat, hilang atau dikirim ulang tidak membuat sesi macet. |
| 13. Validasi dan pemisahan | [0037](0037-statistik-dan-pengukuran-receiver-blood.md) sampai [0039](0039-uji-pemisahan-rtc-host-dan-viewer.md) | Kinerja terukur dan tiga paket tetap dapat dipakai di luar workspace. |

## Deferred

Empat perluasan umum berikut tetap ditunda. Plan 07 hanya membuka kanal input khusus dan menetapkan target pengujian lokal pada macOS. Hasil tersebut tidak menjamin kinerja di semua perangkat atau jaringan.

* **Kandidat yang datang belakangan.** Penambahan kandidat satu per satu melalui signaling dan resolusi nama lokal mDNS menambah jalur masukan di luar pertukaran SDP awal.
* **Renegosiasi umum.** Penggantian identitas video atau codec, memulai ulang ICE dan menambah asosiasi SCTP baru berbeda dari perubahan audio pada sesi yang ada.
* **Kendali kanal oleh aplikasi.** Pemilihan aliran bebas, batas umur atau jumlah percobaan kirim per pesan, dan fragmen beberapa pesan yang saling berselang memerlukan cakupan lebih luas.
* **Jaminan kinerja numerik.** Sasaran latensi, laju frame, kapasitas sesi serentak dan konsumsi sumber daya memerlukan pengukuran yang dapat dibandingkan.

## Di luar pustaka RTC

* Host dan Viewer macOS di Plan 07 adalah konsumen terpisah yang membuktikan integrasi. Aplikasi desktop lengkap, layanan signaling publik, akun, otorisasi pengguna, distribusi aplikasi, kendali input global dan sinkronisasi papan klip tetap di luar cakupan ini.
* Penerimaan dan pemutaran media dari browser di sisi pengirim, pemrosesan mikrofon, codec tambahan, konferensi banyak pihak, simulcast, SVC dan relay TURN.
* Penggantian langsung pustaka C lewat ABI, penyalinan pilihan dependensi atau susunan utas C, serta janji tanpa alokasi atau tanpa penyalinan data. Salinan TailRTC tetap menjadi acuan dengan atribusi dan lisensi asal.

## Legend

* `existing` menandai kemampuan yang sudah ada. Fitur baru berawal dari `planned` dan masuk `in-progress` saat rancangan tersedia. `done` berarti selesai dan `dropped` berarti dikeluarkan dari rilis dengan riwayat tetap tercatat.
* **Rancang (spec)** dicentang saat spesifikasi sudah ditulis dan ditautkan. Kontrak `Proposed` masih dapat ditinjau. Kotak kosong pertama menunjukkan langkah berikutnya.
* **Done when** merangkum hasil yang dapat diamati. Di bawah **Kembangkan**, setiap langkah merujuk kriteria penerimaan (AC) dalam spesifikasi yang sama. Rincian pekerjaan ada di bagian **Build plan**.
* Beta mencakup `/check verify` dan `/test` untuk tiap fitur. GA pada 0005, 0020, 0029, 0033 dan 0039 menambahkan `/check review` dan `/document`. Ulasan rancangan dan pengujian demo tidak mencentang pemeriksaan implementasi fitur.
