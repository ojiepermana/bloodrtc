# Hasil scope 0005 · Identitas peer dan proteksi transport

**Lulus AC-1 sampai AC-4 pada 27 Desember 2026.** [Scope 0005](../0005-identitas-peer-dan-proteksi-transport.md) selesai pada tingkat GA dan [spesifikasi](../../specs/0005-identitas-peer-dan-proteksi-transport.md) berstatus `Accepted`. Panduan [aktivasi transport](../../panduan-rtc.md#mengaktifkan-transport-terlindungi) menjelaskan tanggung jawab aplikasi atas signaling, kapan mengirim media, penanganan kegagalan dan arti penghitung. Perubahan tercatat di [Unreleased](../../../CHANGELOG.md#unreleased).

## Hasil pada satu sesi IPv4

Reviewer memeriksa `d61ca07`. Tester menjalankan `708db0e` yang menambahkan catatan ulasan dan tanda selesai. Perbandingan Git terhadap kedua revisi dan hasil akhir menunjukkan kode Blood, paket, penyedia C dan skrip uji identik. [Laporan pengujian](test-report.md) memuat lingkungan, ID eksekusi, perintah dan hasil terperinci.

| Kriteria | Hasil yang diperlukan | Hasil pengamatan | Bukti dan kode keluar |
| --- | --- | --- | --- |
| AC-1 | Kedua peran pulih dari urutan fragmen dan kehilangan pesan | Pertukaran pulih, satu `Connected`, dua gambar dan balasan input. Pertukaran kedaluwarsa berakhir sekali. | Chromium, dua soket dan [uji native](../../../packages/rtc/scripts/transport_test.c), 0 |
| AC-2 | Identitas dan kedua konteks wajib siap | Sidik salah atau sertifikat absen menghasilkan `IdentityMismatch`. Ketidakcocokan profil atau kegagalan konteks kedua memberi `Protection`. Koneksi dan muatan aplikasi tetap tertahan. | Chromium, native dan [simulasi penyedia](development-report.md), 0 |
| AC-3 | Media dan laporan terlindungi, SCTP di dalam DTLS | Tiap peran menerima dua frame H.264, 50 paket Opus, laporan kedua sumber dan balasan kanal. Peer memeriksa SR, CNAME dan penghitung. | Chromium, vektor native dan [tes Blood](../../../packages/rtc/transport_tests.blood), 0 |
| AC-4 | Kontrol yang tidak sah tidak mengubah sesi | Laporan dari alamat lain, rusak, berulang dan terlalu lama tidak menambah RR. Batas umur 63 dan 64 serta 16 sumber diperiksa. RR sah berikutnya tetap dihitung. | Dua soket, uji native dan [regresi gabungan](bugs/BUG-001.md), 0 |

Kedua mode lulus 60 tes Blood serta 26 skenario Chromium per mode. Lima kelompok uji C, pemeriksaan Blood, lint, sintaks C dengan peringatan sebagai galat dan sintaks Node lulus. Semua perintah penerimaan keluar dengan kode 0.

## Keputusan dan penanggung jawab

Leader GPT-6.3 Astra mengadopsi rancangan yang telah dicentang dan [memulihkan pekerjaan](resume-report.md). Mode semua peran adalah subagent. Tidak ada penugasan Architect baru. Tiga Developer GPT-6.3 Astra (high), termasuk penugasan awal, mengerjakan implementasi terkoordinasi berdasarkan spesifikasi. Leader menulis dan mengintegrasikan tes, memverifikasi perilaku aplikasi serta menyusun dokumentasi. Dua Reviewer GPT-6.2 Sol (high) dan satu Tester GPT-6.2 Sol (medium) bekerja secara independen melalui subagent terpisah. Metadata sesi Codex mengonfirmasi model dan tingkat penalaran.

[Tinjauan pertama dan ulang](review-report.md) mencatat satu putaran perbaikan. [Validasi TWCC](bugs/BUG-001.md), [CNAME laporan](bugs/BUG-002.md) dan [cakupan antrean serta jadwal](bugs/BUG-003.md) selesai. Putusan akhir reviewer adalah *Approve with nits*. Uji tambahan untuk padding eksplisit lulus pada salinan sementara. Pemelihara tes dapat menjadikannya regresi permanen saat memperluas RTCP di 0009. Tidak ada temuan mayor terbuka.

## Riwayat lokal

Repositori `rtc`, cabang `main`, tugas `protection`, basis `a1055031b89ec0a55ccc3d119eb3597120b285f1`. Nama laporan dan `bugs/` relatif terhadap direktori ini. [Verifikasi pengembangan](development-report.md) mencakup implementasi dan perbaikannya. Laporan ulasan dan pengujian mencatat hasil pada kode terintegrasi. Pemeriksaan akhir mencakup status, tautan dan [graf inkremental](../../../graphify-out/GRAPH_REPORT.md).

| Commit | Tahap | Perubahan | Berkas |
| --- | --- | --- | --- |
| `9c3611b6c1ca033c2074faa9e3cb7c9c41f0ae84` | develop | feat(rtc): activate verified DTLS and protect media and reports per source | `spec 0005`, `media.blood`, `native/transport.c`, `session.blood`, `transport.blood`, `video.blood` |
| `e8a03fdf867043b6a0c2a40ba2a69765cf1eb645` | develop | test(rtc): exercise DTLS recovery and protected media with native peers and Chromium | `probe.blood`, `scripts/browser-ipv4.mjs`, `scripts/transport_test.c`, `transport_tests.blood` |
| `2bb7892ace97ba87fa4150c754be2698f7ac233d` | develop | docs(rtc): document protected sessions and record transport verification | `README.md`, `scope 0005`, `development-report.md`, `resume-report.md` |
| `2ca68039297f1772d6e8715b99392edd44bd322f` | review | docs(rtc): record compound control and sender coverage findings | `review-report.md` |
| `f6c8e032f389ea301cbc820019438f50d825eae6` | develop | fix(rtc): validate TWCC compounds and include the negotiated CNAME in sender reports | `media.blood`, `native/transport.c`, `sdp_answer.blood`, `session.blood` |
| `0fa388d8502556a2c3ea7d2ad40b4f417e33afc9` | develop | test(rtc): check malformed feedback, sender counts and queue limits over UDP | `bugs/BUG-001.md`, `bugs/BUG-002.md`, `bugs/BUG-003.md`, `transport_tests.blood` |
| `d61ca07e5c36d094decb1e7420e2d7bad31b9290` | develop | docs(rtc): record verification of transport review fixes | `development-report.md` |
| `708db0e62101bba40ba303517682b48bae907300` | review | docs(rtc): record independent approval of transport fixes | `scope 0005`, `review-report.md` |
| `f3711505e96ad9ae73e74fe6a900a681f1d96e34` | test | docs(rtc): record independent transport acceptance tests | `scope 0005`, `test-report.md` |
| `678f4d35aa82114d760e16f2949166beea6abdd5` | finalize | docs(rtc): accept peer identity and transport protection for scope 0005 | `CHANGELOG.md`, `scope 0005`, `docs/scope/index.md`, `spec 0005`, `docs/specs/index.md` |

Commit penutup memuat laporan ini dan keluaran Graphify. Gunakan `git log -1 -- docs/scope/0005-identitas-peer-dan-proteksi-transport/final-report.md` untuk melihat identitasnya. Tidak ada dependensi baru, migrasi, submodul, urutan penggabungan lintas repositori, push, PR atau rilis.

## Batas dan pemulihan

* Bukti peramban terbatas pada Chromium 161, loopback dan alamat LAN di satu Mac. Pengujian antarperangkat, peramban lain dan sistem operasi lain masih berada di luar bukti ini.
* Hasil soket sibuk disimulasikan pada batas I/O. Pengujian penolakan oleh penyedia memakai harness dan salinan sementara. Penolakan awal server dengan `handshake_failure` sebelum sertifikat tersedia juga dapat dilaporkan sebagai `IdentityMismatch`. Periksa konfigurasi kedua peer serta asal SDP.
* `send_audio` membuktikan jalur Opus terlindungi. Pengolahan umpan balik RTCP lanjutan dan kontrak audio lengkap tetap mengikuti 0009 dan 0013.
* Untuk membatalkan perubahan, pemelihara dapat membalik commit scope 0005 dari yang terbaru ke yang terlama pada cabang pemulihan, lalu menjalankan ulang pemeriksaan Blood dan sesi IPv4. Pertahankan riwayat dan perubahan lain.
