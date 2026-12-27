# 0004 · Hasil pengujian pemilihan peer dan persetujuan ICE

**Lulus, 27 Desember 2026 (UTC).** Keempat [kriteria penerimaan](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md) terpenuhi untuk sesi IPv4 yang tersedia. Kedua mode Blood masing-masing meluluskan 49 tes yang sama, termasuk 14 tes khusus 0004. Chromium meluluskan 22 dari 22 skenario. Jumlah kegagalan, tes yang dilewati dan penolakan masing-masing nol.

## Pelaksanaan

`test-ice-1` menguji `main` pada `3e16a11cc99bbf62e295afe4e38cb710502206cf`. Direktori kerja bersih sebelum pengujian. Selisih 11 komit terhadap `origin/main` di `09f98d658a8bf7507d1e41e00438d1214974fb9a` mencakup 16 berkas, termasuk lima catatan regresi. Sejak revisi yang diulas `b8ea2f0`, hanya [laporan ulasan](review-report.md) yang berubah. Tahap rancang, kembangkan dan verifikasi mengikuti [catatan scope](../0004-pemilihan-peer-dan-persetujuan-ice.md).

Lingkungan lokal memakai macOS 27.3.1 arm64, Apple Clang 21.0.0, Blood 0.0.23, Node.js 26.15.1, Playwright 1.66.1 dan Chromium 161.0.8219.4. Percobaan Chromium memiliki `run_id` `653c652d-6a61-4753-9d6d-55621eee787e`.

| Perintah dari akar paket | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Ketiga panduan tersedia | 0 masing-masing |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Sintaks C lulus tanpa diagnostik | 0 |
| `blood check` | Paket lulus pemeriksaan | 0 |
| `blood lint` | 0 temuan | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 49 dipilih, 49 dijalankan, 49 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 49 dipilih, 49 dijalankan, 49 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0004` | 14 dari 14 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k BUG-00` | 6 dari 6 lulus untuk lima temuan | 0 |
| `node --check scripts/browser-ipv4.mjs` | Sintaks JavaScript lulus | 0 |
| `node scripts/browser-ipv4.mjs` | 22 skenario lulus, 22 port berhasil diikat ulang | 0 |

Blood memperingatkan bahwa penyimpanan ruang kerja memakai cache pengguna dan mengabaikan direktori lokal `.blood`. Perintah tes menonaktifkan cache hasil. Dua kelompok yang dipilih dengan `-k` mengulang sebagian tes dalam rangkaian lengkap.

## Kriteria penerimaan

| Kriteria | Harapan | Pengamatan |
| --- | --- | --- |
| AC-1 | ICE dapat memilih jalur sebelum nominasi dari permintaan masuk yang sah atau jawaban atas pemeriksaan keluar. Kiriman aplikasi menunggu konfirmasi. | Pada dua soket UDP, permintaan tanpa `USE-CANDIDATE` menghasilkan `ice_connected=true`, `nominated=false` dan `confirmed=false`. Kiriman awal menghasilkan `NotReady`. Dalam `wire/outgoing`, perantara menahan permintaan browser. Probe mencatat `nominated=false confirmed=true`, Chromium mendekode dua gambar dan menerima balasan pesan. |
| AC-2 | Hanya jawaban sah dari tujuan transaksi hidup memberi RTT dan memperpanjang izin. Pemeriksaan tujuan aktif tetap berjalan saat calon berganti. | IP, port, sandi atau ID keliru dan paket terpotong gagal memberi RTT. Jawaban sah pada 1.012 ms memberi RTT 12 ms dan tenggat 31.012 ms. Transaksi ke-129 menggusur calon tertua dan mempertahankan transaksi aktif. Pada jam uji selama 35 detik, calon masuk tiap 250 ms. Jeda pemeriksaan aktif tetap 4–6 detik dan sesi terhubung dengan RTT 10 ms. |
| AC-3 | Penolakan 403 sah dari peer aktif atau 30 detik tanpa pembaruan menghentikan keluaran dan menghasilkan satu peristiwa putus. | Izin tetap berlaku pada 29.999 ms dan sesi ditutup tepat pada 30.000 ms sebelum memproses jawaban terlambat atau video tertunda. Dalam `wire/revoke` dan `wire/expire`, probe masing-masing mencatat satu `ConsentRevoked` dan satu `ConsentExpired`. Kedua skenario mencatat `early=0` dan `late=0`. Pengiriman video dan teks berikutnya menghasilkan `Closed`. |
| AC-4 | Penolakan calon hanya menghapus calon. Balasan lama atau berulang tidak mengubah izin atau memulihkan sesi. | Dalam `wire/candidate403`, setelah sesi terhubung, calon mengirim satu penolakan dan pemeriksaan calon berhenti. Dalam `wire/replay`, perantara mengulang balasan sukses dan menyisipkan 403 dengan ID yang telah terpakai. Kedua sesi tetap menampilkan dua gambar dan membalas pesan. Blood mempertahankan RTT serta tenggat setelah pengulangan dan tetap menutup sesi saat sukses tiba sesudah pencabutan. |

## Regresi temuan ulasan

Keenam tes berikut lulus dalam kedua mode Blood.

| Temuan | Perilaku yang diperiksa |
| --- | --- |
| [BUG-001](bugs/BUG-001.md) | Dua tes mendeteksi kedaluwarsa saat mengirim langsung atau dari callback. Transport dilepas, antrean kosong dan pemilik I/O menerima satu peristiwa terminal melalui `poll` atau `poll_with`. |
| [BUG-002](bugs/BUG-002.md) | Permintaan bertanda tangan dengan prioritas nol gagal memilih jalur. Empat jawaban cacat yang ditandatangani ulang tetap menyisakan transaksi untuk jawaban sah dengan RTT 12 ms. |
| [BUG-003](bugs/BUG-003.md) | Jawaban pertama pada 7.010 ms memberi RTT 6.010 ms dan tenggat 37.010 ms. Kiriman terakhir pada 7.000 ms menempatkan pemeriksaan berikutnya pada 11.000–13.000 ms. |
| [BUG-004](bugs/BUG-004.md) | Status DTLS dan koneksi baru terlihat ketika jalur terlindungi mendapat persetujuan. Keduanya kembali salah saat sesi ditutup. |
| [BUG-005](bugs/BUG-005.md) | Setelah A terpilih pada 1.012 ms lewat kedua arah seleksi, soket B tetap kosong hingga 1.249 ms dan menerima ID baru pada 1.250 ms. Jadwal A tetap mandiri. |

## Integrasi dan batas pengamatan

Playwright menjalankan sembilan skenario melalui perantara UDP, tujuh pada loopback, lima pada alamat LAN lokal dan satu dengan persetujuan tertunda. Kesepuluh skenario yang diamati perantara mencatat nol datagram aplikasi sebelum izin dan sesudah izin hilang. Regresi mencakup negosiasi SDP, video nonaktif, identitas berbeda, penutupan dalam callback dan pertukaran pesan besar.

Browser dan probe berjalan pada satu Mac. Skrip membangun probe dalam mode bawaan. Pengujian native rilis pada laporan ini mencakup rangkaian Blood. Tes batas waktu memeriksa antrean video dan penolakan pengiriman pesan. Skrip tidak memaksa antrean RTCP, RTX dan audio terisi bersamaan saat izin berakhir.
