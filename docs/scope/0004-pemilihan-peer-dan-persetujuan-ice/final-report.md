# 0004 · Pemilihan peer dan persetujuan ICE

[Scope 0004](../0004-pemilihan-peer-dan-persetujuan-ice.md) **done** · [Spesifikasi 0004](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md) **Accepted** · 27 Desember 2026

Sesi dapat memilih jalur IPv4 sebelum browser menominasikannya. Untuk mulai mengirim video, aplikasi tetap menunggu `Connected`. Untuk membalas pesan, tunggu `ChannelOpened("input")`. [Panduan pemakaian](../../panduan-rtc.md#memantau-persetujuan-ice) menjelaskan cara membaca status dan menerima pemberitahuan terakhir.

## Kriteria penerimaan

| Kriteria | Hasil |
| --- | --- |
| AC-1 | Permintaan STUN yang sah tanpa `USE-CANDIDATE` membuat `ice_connected` benar dan `nominated` tetap salah. Balasan pemeriksaan keluar juga dapat memilih jalur lebih dulu. |
| AC-2 | Hanya satu balasan terautentikasi dari IP dan port tujuan untuk transaksi yang masih hidup pada generasi yang sama memberi RTT dan memperbarui izin aktif. Sampel uji 12 ms. Tabel 128 transaksi mempertahankan pemeriksaan aktif ketika calon terus masuk. |
| AC-3 | Penolakan 403 aktif atau tercapainya tenggat 30.000 ms menghentikan kiriman. Setiap kasus menghasilkan satu `Disconnected`. Pengamatan UDP mencatat nol datagram aplikasi setelah izin berakhir. |
| AC-4 | Penolakan calon B tidak mengganggu pengiriman ke A. ID terpakai, balasan terlambat dan paket cacat tidak memperpanjang izin atau menghidupkan kembali sesi. |

## Pelaksanaan dan ulasan

Leader GPT-6.3 Astra (ultra) mengadopsi rancangan yang sudah dicentang. Tidak ada pekerjaan tersisa untuk Architect. Tiga subagent Developer GPT-6.3 Astra (high) mengerjakan implementasi dan dua putaran perbaikan. Penulisan tes dan verifikasi aplikasi dilakukan oleh Leader. Tiga subagent Reviewer GPT-6.2 Sol (high) meninjau implementasi dan perbaikannya. Sol menyetujui `b8ea2f0`. Subagent Tester GPT-6.2 Sol (medium) menguji `3e16a11`. Hanya laporan review yang berubah di antara kedua revisi. Codex mengonfirmasi model dan tingkat penalaran. Subagent Reviewer keempat, GPT-6.2 Sol (high), menyetujui revisi dokumentasi `c89dca0` setelah memeriksa status, jumlah dan 118 tautan lokal. Seluruh temuan telah ditutup.

Dua temuan mayor dan tiga minor diselesaikan. [BUG-001](bugs/BUG-001.md) memperbaiki pengiriman peristiwa kedaluwarsa kepada pemanggil. [BUG-002](bugs/BUG-002.md) menambah uji atribut STUN cacat dengan tanda integritas yang sah. [BUG-003](bugs/BUG-003.md) memperbaiki jadwal ketika balasan awal datang terlambat. [BUG-004](bugs/BUG-004.md) mempertahankan waktu publikasi DTLS sesuai spesifikasi 0023 dengan tes baru. [BUG-005](bugs/BUG-005.md) memastikan pemeriksaan calon lain langsung mengikuti jeda 250 ms setelah pemilihan.

[Verifikasi pengembangan](development-report.md) · [Ulasan independen](review-report.md) · [Pengujian independen](test-report.md)

## Hasil uji pada kode akhir

| Pemeriksaan | Lulus | Gagal | Dilewati |
| --- | ---: | ---: | ---: |
| Blood bawaan, tanpa cache hasil | 49 | 0 | 0 |
| Blood native rilis, tanpa cache hasil | 49 | 0 | 0 |
| Chromium dengan probe bawaan | 22 | 0 | 0 |
| Chromium dengan probe rilis | 22 | 0 | 0 |

Kedua mode Blood menjalankan rangkaian yang sama. Dari 49 tes, 14 khusus untuk 0004, termasuk enam tes regresi untuk lima temuan. Pemeriksaan C dan JavaScript serta `blood check` dan `blood lint` lulus dengan kode 0. Lint mencatat nol temuan.

Sol menjalankan skrip Chromium bawaan dengan ID `653c652d-6a61-4753-9d6d-55621eee787e`. Leader juga menjalankan 22 skenario yang sama dengan ID `7e23ee5f-de60-42e9-a977-008043a23544`. Salinan sementara skrip kedua menambahkan `--release` pada perintah build dan menulis probe ke direktori terpisah. Skenario dan pemeriksaan hasil tetap sama. Kedua percobaan mencakup tiga skenario baru, `wire/outgoing`, `wire/candidate403` dan `wire/replay`.

## Status dan dokumentasi

Seluruh tahap scope dicentang. [Indeks scope](../index.md) mencatat satu demo, tiga scope selesai dan 22 dalam pengerjaan. [Indeks spesifikasi](../../specs/index.md) mencatat tiga spesifikasi diterima dan 22 usulan. Panduan [AGENTS.md](../../../AGENTS.md) mengikuti pendekatan Tracer Bullet yang tercantum di indeks scope. [Laporan graf](../../../graphify-out/GRAPH_REPORT.md) memuat hasil pembaruan inkremental.

## Batas dan pemulihan

Pengujian memakai Chromium pada satu Mac arm64 dengan alamat loopback dan LAN setempat. Pengamatan mencakup video H.264 dan pesan DataChannel. Pengiriman audio, RTX, laporan kontrol keluar, IPv6, migrasi jalur dan pengujian lintas perangkat tetap mengikuti scope berikutnya. Aplikasi harus memanggil `poll` secara berkala, termasuk ketika tidak ada data.

Seluruh commit berada di `main` lokal pada repo `streamlyrtc`, tugas `ice`. Tidak ada push, PR, merge, perubahan dependensi atau migrasi data. Untuk membatalkan pekerjaan ini, pilih commit dengan trailer `Scope-Id: 0004-pemilihan-peer-dan-persetujuan-ice` dan gunakan `git revert` dari yang terbaru hingga terlama. Pertahankan pekerjaan di luar scope.

## Riwayat Git

Basis `09f98d6`. Perubahan kode terakhir ada di `3807aa5`. Commit penutup memuat laporan ini dan keluaran Graphify inkremental. Berkas bukti dalam tabel berada di direktori laporan ini.

| Commit | Tahap | Ringkasan Git | Berkas |
| --- | --- | --- | --- |
| `dc633753` | develop | feat(rtc): select a controlled ICE path and bind consent to live transactions | `spec 0004`, `ice.blood`, `session.blood` |
| `70e31d60` | develop | test(rtc): exercise peer selection and consent over UDP and Chromium | `ice_tests.blood`, `probe.blood`, `scripts/browser-ipv4.mjs` |
| `ab4d6841` | develop | docs(rtc): document active consent and verify ICE acceptance criteria | `AGENTS.md`, `README.md`, `scope 0004`, `development-report.md` |
| `161fc271` | review | docs(rtc): record independent review of consent timing and terminal events | `review-report.md` |
| `3961c23c` | develop | fix(rtc): deliver send-side expiry once and pace checks from the latest send | `README.md`, `ice.blood`, `session.blood` |
| `71968ed2` | develop | test(rtc): cover consent events, malformed attributes and delayed confirmations | `bugs/BUG-001.md`, `bugs/BUG-002.md`, `bugs/BUG-003.md`, `bugs/BUG-004.md`, `ice_tests.blood` |
| `faf27f49` | develop | docs(rtc): verify the four review findings on the integrated ICE changes | `development-report.md` |
| `ccc99b84` | review | docs(rtc): confirm consent fixes and identify a candidate timer transition | `review-report.md` |
| `3807aa53` | develop | fix(rtc): apply the slower candidate interval as soon as a peer is selected | `bugs/BUG-005.md`, `ice.blood`, `ice_tests.blood` |
| `b8ea2f0f` | develop | docs(rtc): record the two-peer timing regression and full retest | `development-report.md` |
| `3e16a11c` | review | docs(rtc): approve ICE integration and the corrected candidate interval | `review-report.md` |
| `3a552387` | test | test(rtc): record independent ICE acceptance on Blood and Chromium | `scope 0004`, `test-report.md` |
| `c89dca0f` | finalize | docs(rtc): mark ICE selection and consent accepted across both indexes | `scope 0004`, `docs/scope/index.md`, `spec 0004`, `docs/specs/index.md` |
| `e7ed1015` | review | docs(rtc): approve the ICE acceptance records and area totals | `review-report.md` |
