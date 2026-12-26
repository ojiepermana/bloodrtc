# 0002 · Hasil pengujian sesi IPv4

**Lulus, 26 Desember 2026.** Seluruh kriteria [spesifikasi 0002](../../specs/0002-video-dan-input-dalam-satu-sesi-ipv4.md) terpenuhi. Kedua eksekusi Blood meluluskan 17 tes yang sama, termasuk 3 regresi RTP dan RTCP. Chromium meluluskan 16 skenario. Tidak ada kasus gagal, dilewati atau ditolak.

Subagent `tester01` menguji `main` pada HEAD `0d0123a1338a0d7ee04178c782cff25018cee3ba`. Perbandingan terhadap `origin/main` (`11d537fd83f41a64f949e0865e2268c91c41ff7c`, juga titik temu kedua riwayat) mencakup 21 berkas. Hanya laporan tinjauan yang berubah sejak `96f461a`. Direktori kerja bersih sebelum pengujian.

## Pelaksanaan

Lingkungan lokal memakai macOS 27.3.1 arm64, Blood 0.0.23, Node.js 26.15.1 dan Chromium 161.0.8219.4 melalui Playwright. Identitas percobaan browser (`run_id`) adalah `1bfe924e-77b8-4a9c-b41f-189f49b8245d`.

| Perintah dari akar paket | Hasil | Kode keluar |
| --- | --- | --- |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Kedua berkas C lolos tanpa diagnostik | 0 |
| `blood check` | Pemeriksaan paket lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 17 dijalankan, 17 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 17 dijalankan, 17 lulus | 0 |
| `blood lint` | 0 temuan | 0 |
| `node scripts/browser-ipv4.mjs` | 5 skenario loopback dan 5 LAN, 2 pesan besar di loopback serta 4 lewat perantara UDP lokal lulus | 0 |

Blood memperingatkan bahwa penyimpanan ruang kerja memakai cache pengguna dan mengabaikan direktori lokal `.blood`. Kedua perintah tes menonaktifkan cache hasil.

## Kriteria penerimaan

| Kriteria | Hasil yang diharapkan | Hasil pengamatan |
| --- | --- | --- |
| AC-1 | Satu port UDP untuk video dan kanal opsional | Jawaban memakai port yang diikat, kandidat IPv4 yang dipilih, PT 96 dan H.264 mode 1. Bagian SCTP memakai port yang sama saat ditawarkan dan absen pada sesi video saja. |
| AC-2 | Kiriman dini ditolak sampai alamat dan identitas sah | Video dan teks menghasilkan `NotReady` pada fase Bound, Checking dan Securing. Teks juga ditolak sebelum OPEN. Saat tiga balasan ICE ditahan, perantara mencatat nol datagram aplikasi dini. Sidik salah menghasilkan `IdentityMismatch` tanpa Connected, gambar atau pesan. |
| AC-3 | Browser menampilkan A lalu B dengan dan tanpa kanal | Pada loopback dan LAN, Chromium mendekode dua gambar dan membaca piksel merah lalu biru (`AB`) pada kedua varian. Sesi video saja mencatat nol pembukaan kanal dan nol pesan. |
| AC-4 | Satu pesan menghasilkan satu pemberitahuan dan satu balasan utuh | Pada kanal `input` di loopback dan LAN, probe menerima `ping:17` sekali dan browser membaca satu `pong:17`. Kedua peran DTLS lulus. |
| AC-5 | Port segera tersedia setelah tutup dan sesi lama berhenti | Pengikatan ulang eksklusif port yang sama berhasil pada 16 dari 16 skenario saat proses pengirim masih hidup, termasuk salah identitas dan penutupan dari callback. Kiriman setelah tutup menghasilkan `Closed`. |

## Regresi

- [BUG-001](bugs/BUG-001.md) lulus. Untuk 245.760 dan 262.144 byte, probe memeriksa setiap byte dan menerima tepat dua pesan per sesi. Browser menerima balasan ukuran yang sesuai lalu `pong:17` setelah pesan pendek berikutnya. Tes Blood juga memeriksa pemulihan setelah ukuran berlebih atau identitas fragmen berubah.
- [BUG-002](bugs/BUG-002.md) lulus. Tes Blood memeriksa batas 29.999 dan 30.000 ms, balasan terlambat, antrean keluar serta penolakan dari sumber atau dengan autentikasi yang salah. Pada jalur aktif, 403 yang sah menghasilkan satu `ConsentRevoked` dan enam pembaruan tanpa balasan menghasilkan satu `ConsentExpired`. Keduanya mencatat nol datagram aplikasi terlambat. Pengiriman dan `poll` selanjutnya menghasilkan `Closed`.

Pengujian LAN memakai alamat IPv4 antarmuka jaringan pada komputer yang sama dengan browser. Komunikasi antardua perangkat fisik belum diuji.
