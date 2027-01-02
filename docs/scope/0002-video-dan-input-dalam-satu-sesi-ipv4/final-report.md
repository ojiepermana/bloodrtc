# Sesi IPv4 pertama · hasil 0002

[Scope](../0002-video-dan-input-dalam-satu-sesi-ipv4.md) **done** · [Spec](../../specs/0002-video-dan-input-dalam-satu-sesi-ipv4.md) **Accepted** · Tugas `ipv4` · 26 Desember 2026

Aplikasi Blood menjawab tawaran browser, mengirim H.264 dan menanggapi pesan teks pada kanal `input` melalui satu port UDP. Kelima kriteria lulus. Versi yang disetujui Sol adalah `96f461a`. Tester memeriksa `0d0123a`, yang hanya menambahkan hasil ulasan. [Panduan lokal](../../panduan-rtc.md#menjalankan-sesi-ipv4) mencakup penyiapan, contoh API dan cara mengulangi pengujian.

## Hasil yang dapat diperiksa

| Kriteria | Pemeriksaan | Hasil |
| --- | --- | --- |
| AC-1 | Bandingkan soket, SDP dan kandidat yang digunakan browser. | Satu port, H.264 PT 96 mode 1, `rtcp-mux` dan SCTP bila ditawarkan. |
| AC-2 | Coba kirim sebelum siap, tunda balasan ICE, ganti sidik sertifikat, lalu putuskan izin aktif. | Kiriman dini ditolak, tanpa keluaran aplikasi. Sidik keliru mencegah koneksi. Penolakan 403 yang sah atau kedaluwarsa 30 detik menghentikan sesi masing-masing sekali. |
| AC-3 | Kirim dua gambar pada waktu RTP 90.000 dan 93.000, dengan dan tanpa kanal. | Chromium mendekode dan menampilkan merah lalu biru di loopback dan LAN. |
| AC-4 | Kirim `ping:17`, lalu coba pesan besar di sesi terpisah. | Satu notifikasi dan satu `pong:17`. Pesan 245.760 dan 262.144 byte diterima utuh dan pesan pendek berikutnya tetap terbalas. |
| AC-5 | Tutup berulang, tutup dari callback dan amati sesi gagal. | Port dapat diikat ulang saat proses pengirim masih hidup di setiap skenario. |

[Verifikasi](development-report.md) · [Ulasan independen](review-report.md) · [Perintah, lingkungan dan hasil uji](test-report.md)

GPT-6.3 Astra memimpin sesuai pilihan pemilik proyek. Rancangan yang telah dicentang diadopsi. Dua subagent Developer Astra mengerjakan implementasi dan satu putaran perbaikan. Koordinator menangani integrasi, verifikasi dan sebagian pengujian. Dua subagent peninjau GPT-6.2 Sol memeriksa kode. Yang pertama menemukan [pembacaan parsial SCTP](bugs/BUG-001.md) dan [celah uji izin ICE aktif](bugs/BUG-002.md). Yang kedua mengonfirmasi keduanya selesai. Subagent Tester Sol menjalankan pengujian pada revisi yang disetujui.

Tester mencatat 17 dari 17 tes Blood lulus tanpa cache pada mode bawaan dan native rilis. Pemeriksaan C dan Blood, lint serta 16 skenario Chromium lulus, semuanya dengan kode keluar 0. Percobaan browser Tester memakai `1bfe924e-77b8-4a9c-b41f-189f49b8245d`. Koordinator juga meluluskan 16 skenario di salinan terpisah dengan opsi build `--release` untuk probe, percobaan `60e80715-5094-4a09-83d7-a897ab666cdd`.

Setelah tahap uji lulus, peninjau Sol memeriksa empat dokumen status dan memastikan kode serta tes tetap identik. Status 24 spesifikasi lainnya tetap `Proposed`. Jalur spesifikasi 0002 tidak berubah.

## Riwayat di repositori streamlyrtc

Seluruh baris di bawah milik tugas `ipv4` pada `main`. Nama laporan dan temuan merujuk direktori ini. Commit penutup memuat laporan ini dan graf proyek.

| Commit | Tahap | Ringkasan Git | Berkas |
| --- | --- | --- | --- |
| `ff61670` | develop | `build(rtc): prepare pinned native providers and local browser tests` | `.gitignore`, `spec 0002`, `scripts/prepare-rtc.sh`, `test-preferences.json` |
| `ac649bb` | develop | `feat(rtc): send H.264 and input over one verified IPv4 session` | `ice.blood`, `native/sctp.c`, `native/transport.c`, `package.blood`, `sdp.blood`, `session.blood`, `transport.blood`, `video.blood` |
| `0073e30` | develop | `test(rtc): exercise session gates and real browser playback` | `README.md`, `probe.blood`, `scripts/browser-ipv4.mjs`, `session_tests.blood` |
| `8ec19f1` | develop | `docs(rtc): record IPv4 runtime checks against the five acceptance criteria` | `scope 0002`, `development-report.md` |
| `127a178` | review | `docs(rtc): record partial SCTP reads and missing consent checks` | `review-report.md` |
| `e20f49d` | develop | `fix(rtc): assemble bounded SCTP records through the end of each message` | `native/sctp.c`, `session.blood`, `transport.blood` |
| `fad9936` | develop | `test(rtc): cover active consent loss and large input on the wire` | `probe.blood`, `scripts/browser-ipv4.mjs`, `session_tests.blood` |
| `96f461a` | develop | `docs(rtc): document reproduction and checks for both review findings` | `bugs/BUG-001.md`, `bugs/BUG-002.md`, `development-report.md` |
| `0d0123a` | review | `docs(rtc): record independent approval of the IPv4 session fixes` | `review-report.md` |
| `604c4d8` | test | `test(rtc): record the IPv4 session acceptance results` | `scope 0002`, `test-report.md` |
| `1730c9e` | finalize | `docs(rtc): mark the first IPv4 session done and its specification accepted` | `scope 0002`, `docs/scope/index.md`, `spec 0002`, `docs/specs/index.md` |
| `c1c6c8e` | review | `docs(rtc): confirm acceptance records match the tested revision` | `review-report.md` |

## Batas dan pemulihan

Uji browser memakai Chromium di macOS arm64 pada satu komputer. LAN menggunakan IP antarmuka lokal. Uji ini belum mencakup dua perangkat, browser lain, audio, IPv6 atau migrasi alamat. Aplikasi tetap bertanggung jawab atas signaling tepercaya, izin menjalankan input dan pemanggilan `poll` secara berkala. Browser memulai pemeriksaan ICE.

Pustaka lokal OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0 diakses melalui FFI. Logika sesi berada di Blood. Skrip menyiapkan dependensi dan alat uji tanpa memasukkan biner ke Git. Preferensi `blood test` tersimpan di [test-preferences.json](../../../test-preferences.json).

Semua commit fitur ada di `main` lokal. Tidak ada push atau PR untuk 0002. Untuk membatalkan perubahan, identifikasi commit dengan trailer `Scope-Id: 0002-video-dan-input-dalam-satu-sesi-ipv4` dan gunakan `git revert` dari yang terbaru. Pertahankan perubahan lain termasuk `11d537f` dan `c69237a`. Tidak ada migrasi data.
