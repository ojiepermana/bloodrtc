# Hasil 0019 · Migrasi alamat peer

[Scope 0019](../0019-migrasi-alamat-peer.md) selesai pada tingkat Beta. [Spesifikasi](../../specs/0019-migrasi-alamat-peer.md) diterima. Peer dapat berpindah alamat melalui nominasi dan pemeriksaan balik tanpa membuka ulang kanal atau mereset urutan media.

| Kriteria | Bukti pada 6bad4fc |
| --- | --- |
| AC-1 | Pertukaran DTLS tetap pada pemenang. Server memverifikasi cookie klien. Pesan dalam satu record dan fragmen terbalik berhasil. |
| AC-2 | Balasan kanal tetap melalui jalur lama sampai pemeriksaan balik baru berhasil. |
| AC-3 | Respons lama, penolakan, penggusuran dan kedaluwarsa calon tidak mengganggu jalur aktif. Data dari alamat lama diabaikan. |
| AC-4 | IPv4 ke IPv6 dan sebaliknya mempertahankan satu Connected, SSRC dan nomor RTP. Dua frame terdekode dan dua pesan terbalas. |

[Rancangan diadopsi](resume-report.md). Sol 6.2 high mengimplementasikan fitur dan tiga perbaikan. Astra 6.3 medium menulis tes dan [memverifikasi implementasi](development-report.md). [Ulasan independen Terra 6.1 high](review-report.md) menyetujui sumber setelah ketiga temuan selesai. [Tester Sol 6.2 medium](test-report.md) meluluskan 128 tes Blood, 11 tes sesi, 19 tes video, dua migrasi dan empat sesi dua keluarga. Pemimpin memeriksa 38 regresi Chromium. Perubahan sesudah 6bad4fc terbatas pada laporan, status dan graf.

Pengujian berlangsung di satu komputer macOS arm64 dengan relay loopback untuk migrasi. Batas isi Hello bersama pesan lanjutan setelah perakitan adalah 16.372 byte. Tidak ada perubahan API publik atau penyimpanan. Untuk membatalkan, balikkan commit scope dari terbaru ke terlama, ulangi tes dan perbarui graf secara inkremental.

## Integrasi

Repositori rtc, main, tugas migration. Pengguna meminta push langsung ke origin/main tanpa PR. Commit penutup memuat laporan ini dan graf inkremental.

| Tahap | Commit dan judul | Berkas |
| --- | --- | --- |
| develop | `3f5a89b26f313bd22a100b574179bae51d5a59dd` feat(rtc): migrate peer paths after fresh ICE consent | `ice.blood`, `session.blood` |
| develop | `cde528b2ddecf30a21ec979bae5c74dda0d11f9f` test(rtc): verify competing nominations and cross-family migration | `migration_tests.blood`, `scripts/browser-ipv4.mjs` |
| develop | `a9cf2457fa81dafef1b028e2cbfc12901a67005d` test(rtc): assert media delivery only to the handshake winner | `migration_tests.blood` |
| develop | `d67dcc39dd7cea80d13bf0b589adc62fbd9a3b73` docs(rtc): describe migration and record runtime verification | `README.md`, `docs/scope/0019-migrasi-alamat-peer.md`, `development-report.md`, `resume-report.md` |
| develop | `5d396f1a5fe4c3ff83ba205bf78c17f65176f0cc` fix(rtc): validate the opening DTLS handshake before selecting a path | `bugs/BUG-001.md`, `development-report.md`, `ice.blood`, `migration_tests.blood`, `native/transport.c`, `session.blood`, `transport.blood` |
| develop | `1c2d57aa54652fcf4a1f82bc17f210a8fb599d0d` fix(rtc): recognize DTLS client progress during cookie exchange | `bugs/BUG-002.md`, `development-report.md`, `resume-report.md`, `native/transport.c`, `scripts/session-test.sh` |
| develop | `6bad4fcb64df5c4b68329d789b88d0d16d72e120` fix(rtc): preserve combined DTLS server handshake records | `bugs/BUG-003.md`, `development-report.md`, `ice.blood`, `migration_tests.blood`, `native/transport.c` |
| review | `9e779a34f3c02bdf1f5d0e567140bd72b4e877bd` docs(rtc): record independent approval of peer migration | `review-report.md` |
| test | `41e9b1be25fe5a9930d2c01d08d3ed69beb16148` docs(rtc): record peer migration acceptance and regression results | `test-report.md` |
| finalize | `838f3a5de939807f9d2e7c0855594f0628d7c031` docs(rtc): accept scope 0019 peer address migration | `docs/scope/0019-migrasi-alamat-peer.md`, `docs/scope/index.md`, `docs/specs/0019-migrasi-alamat-peer.md`, `docs/specs/index.md` |
