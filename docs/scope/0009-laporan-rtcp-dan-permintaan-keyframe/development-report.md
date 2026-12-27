# Verifikasi RTCP 0009

Basis main a53944f, tugas rtcp. Rancangan pada baris 11 sudah selesai. Metadata Codex mengonfirmasi Sol 6.2 high sebagai Developer terkoordinasi dan Astra 6.3 medium sebagai penulis tes di sesi utama. Keduanya bekerja pada jalur satu sesi IPv4. Tidak ada migrasi atau dependensi baru.

| Kriteria | Bukti pada macOS arm64 |
| --- | --- |
| AC-1 | Dua peer DTLS di loopback membuka SR 28 byte diikuti SDES. Video dan audio memakai satu NTP, masing-masing 90 dan 48 tick per ms. Belum ada putaran pada 499 ms, dua laporan pada 500 ms, dan hanya dua lagi pada 5000 ms. |
| AC-2 | Selisih 8192 dikurangi 4096 melintasi batas NTP menghasilkan 62,5 ms. SSRC audio, LSR nol, asing atau kedaluwarsa dan waktu tak masuk akal mempertahankannya. Blok kedua yang cocok diterima. |
| AC-3 | PLI pada 0 ms dan FIR pada 302 ms lolos. Nomor 7 pada 100 dan 301 ms dihitung sekali. Batas 299 dan 300 ms, dua peminta, perputaran nomor 255 ke 0, izin SDP dan padding diuji. |
| AC-4 | Peer mengirim RR, PLI dan FIR melalui SRTCP. Ekor terpotong dan autentikasi gagal tidak mengubah RTT atau penghitung. Datagram sah memicu satu callback poll_with. Salinannya tidak mengubah hasil. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (77/77 termasuk enam tes 0009) dan uji C di README (5/5) keluar dengan kode 0. Lint menyarankan peninjauan ukuran VideoFrame 72 byte yang sudah ada. Uji Chromium awal melalui `node scripts/browser-ipv4.mjs` memperlihatkan 50 paket audio dan laporan audio/video pada activeBundle dan bundle. Penguji independen memeriksa ulang revisi akhir setelah penyesuaian presisi NTP.

Riwayat memakai 64 SR video dan maksimal 16 peminta FIR per sesi sesuai batas sumber transport. NACK, TWCC dan acuan waktu tangkap bersama tetap mengikuti scope masing-masing.

## Perbaikan setelah ulasan

[BUG-001](bugs/BUG-001.md) mengoreksi penanganan peminta ke-17 ketika 16 peminta sebelumnya mengisi riwayat dalam satu datagram gabungan. Riwayat sekarang mengikuti urutan aktivitas. Tes terarah lulus, termasuk pengulangan yang memperbarui urutan. `blood check`, `blood lint` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus dengan kode 0, 78/78 termasuk tujuh tes 0009. Saran VideoFrame tetap ada.

Ulasan kedua membuktikan bahwa penggantian entri masih meloloskan pengulangan dari peminta kedua. Tes tambahan gagal sebelum perbaikan dan lulus setelahnya. Versi akhir mempertahankan satu nomor per SSRC peminta sepanjang sesi. Batas 16 konteks SRTCP tetap berlaku pada penyedia. Peminta di dalam datagram gabungan dapat berjumlah lebih banyak. Pemeriksaan, lint dan 78 tes tanpa cache kembali lulus.
