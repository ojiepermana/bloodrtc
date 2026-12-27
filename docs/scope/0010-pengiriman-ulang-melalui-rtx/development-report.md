# Verifikasi pengiriman ulang RTX

Tugas rtx pada main, basis 43f27f0. Metadata Codex mengonfirmasi Developer Sol 6.2 high untuk kode produksi 5add18e dan Leader Astra 6.3 medium untuk tes ea30c2e. Rancangan sudah dicentang. Jalur uji menggunakan dua sesi DTLS dan UDP IPv4 pada macOS.

| Kriteria | Pengamatan |
| --- | --- |
| AC-1 | Jawaban memilih PT 109 dari dua pasangan untuk PT 108 dan mengumumkan FID. Dengan apt 96, PLI tetap menghasilkan RequestKeyframe. Tanpa NACK umum, laporan kehilangan diabaikan. |
| AC-2 | Penerima membuka SRTP dan membaca OSN 65535, 0, 1. Ketiga muatan cocok, timestamp 12345 tetap, marker hanya pada paket terakhir. TWCC 100 sampai 102 menjadi 103 sampai 105. SSRC audio, RTX dan asing, autentikasi gagal serta replay tidak menambah NACK. |
| AC-3 | RTT 20 ms menahan duplikat pada 12 ms dan mengizinkan pada 13 ms. Umur 2000 ms diterima, 2001 ms dan slot tertimpa memicu keyframe. Empat kombinasi RTT 14 atau 15 ms dan antrean 39 atau 40 ms membatasi sukses pada 24, 16, 40 atau 24 paket. Saat utang penuh, pemeriksaan berhenti tanpa keyframe. Kredit kembali setelah waktu maju. |
| AC-4 | Soket tanpa izin broadcast menolak tujuan uji. Nomor RTX dan TWCC maju, kredit tetap 100 byte dan slot TWCC 6 kosong. NACK berikutnya berhasil, memakai 34 byte dan mencatat sampel 7. Total video menjadi 66 byte termasuk perbaikan. |

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (85/85 termasuk tujuh [tes RTX](../../../rtx_tests.blood)), [uji penerima](../../../scripts/video-test.sh) (4/4) dan uji C di README (5/5) keluar dengan kode 0. Lint menyarankan peninjauan ukuran VideoFrame yang sudah ada. Uji penerima menguras SR pertama sebelum NACK agar jadwal laporan tidak memotong waktu tunggu. Lima pengulangan terarah lulus setelah penyesuaian itu.

Pembatas memakai target awal yang dibatasi konfigurasi. Sinyal penundaan dan beban diuji dengan nilai terkendali. Penjadwalan video serta estimator langsung mengikuti 0011 dan 0012.

Regresi Chromium via `node scripts/browser-ipv4.mjs` memperlihatkan dua gambar terdekode dan 50 paket audio pada activeBundle. Bukti nomor asli berasal dari peer SRTP terisolasi.

## TEST-001 · RTX tanpa TWCC

Ulasan pertama menemukan celah cakupan pada AC-2. Astra menambah dua variasi pada uji penerima. Setelah membuka SRTP, peer membaca OSN 513 sesudah header 12 byte dan sesudah header 20 byte dengan playout delay saja. Nomor RTX 177, SSRC, timestamp, marker dan muatan cocok. TWCC tidak maju dan riwayatnya tetap kosong. Developer Sol 6.2 medium memeriksa tambahan ini tanpa mengubah produksi. `scripts/video-test.sh` (5/5), `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` (85/85) keluar dengan kode 0. Regresi Chromium selesai dengan 30/30 skenario pada kode produksi yang sama.
