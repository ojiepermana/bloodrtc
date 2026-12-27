# 0009 · Hasil uji laporan RTCP dan permintaan keyframe

**Lulus untuk AC-1 sampai AC-4 dan regresi BUG-001.** Pada 27 Desember 2026 (UTC), penguji independen `test9` memeriksa perubahan `a53944f..e9e09b8` dan menjalankan uji dari akar paket pada `main` di `e9e09b8`. Direktori kerja bersih saat pengujian dimulai.

## Bukti penerimaan

Tujuh tes [RTCP](../../../rtcp_tests.blood) memeriksa [spesifikasi 0009](../../specs/0009-laporan-rtcp-dan-permintaan-keyframe.md) dengan waktu terkendali dan dua sesi pada loopback IPv4.

| Kriteria | Hasil pengamatan |
| --- | --- |
| AC-1 | Saat RTP masih mengantre, jumlah percobaan SR tetap nol. Sesudah pengiriman, penerima membuka SR video dan audio dengan NTP yang sama, masing-masing 90 dan 48 tick RTP per ms. Setiap SR mencatat satu paket dengan 4 oktet video atau 3 oktet audio. Pada 499 ms jumlah percobaan tetap. Putaran awal, 500 ms dan 5.000 ms menghasilkan total enam laporan tanpa susulan. |
| AC-2 | Saat waktu NTP ringkas melewati batas 32 bit, selisih 8.192 dikurangi DLSR 4.096 menghasilkan RTT 62,5 ms. SSRC audio, LSR nol, asing atau kedaluwarsa, serta durasi nol atau negatif mempertahankan sampel. Blok video kedua yang cocok tetap diproses. Setelah 64 LSR baru, sampel dari entri tertua yang masih tersimpan menghasilkan 125 ms. |
| AC-3 | PLI pada 0 ms memicu permintaan. FIR 7 pada 100 ms dihitung sekali dan pengulangannya pada 301 ms diabaikan. FIR 8 pada 302 ms memicu permintaan berikutnya. PLI dan FIR berbagi batas 300 ms. Tes juga memeriksa peralihan 255 ke 0, dua peminta berbeda, sasaran audio, izin SDP dan pengisi di akhir paket. |
| AC-4 | RR, PLI dan FIR dalam satu datagram SRTCP dengan bagian akhir terpotong atau isi yang diubah mempertahankan RTT dan penghitung. Datagram sah memicu satu panggilan balik `RequestKeyframe` melalui `poll_with`. Saat salinannya tiba, RTT tetap dan penghitung RR, PLI serta FIR masing-masing tetap satu. |

**[BUG-001](bugs/BUG-001.md) lulus.** Satu datagram SRTCP berisi FIR nomor 7 dari 16 peminta memicu satu permintaan. Peminta ke-17 memicu permintaan kedua setelah 300 ms. Pengulangan dari peminta 1, 17, 16 dan 2 tetap diabaikan sesudah jeda berikutnya. Nilai `fir_count` tetap 2. Tes memakai SRTCP untuk 16 peminta pertama dan memanggil `control_feedback` langsung untuk langkah berikutnya. Memori riwayat bertambah sesuai jumlah SSRC peminta unik sepanjang sesi.

## Lingkungan dan eksekusi

macOS 27.3.1 arm64, Blood 0.0.23, Apple Clang 21.0.0, Node.js 26.15.1 dan Chromium 161.0.8219.4. Semua perintah di tabel keluar dengan kode 0.

| Perintah | Hasil |
| --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Ketiga panduan tersedia |
| `git diff --check a53944f..e9e09b8` | Lulus |
| `blood check` | Lulus |
| `blood lint` | Satu saran `large_copy_struct` untuk `VideoFrame` berukuran 72 byte dengan ambang 64 byte |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 78/78 lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 78/78 lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0009` | 7/7 lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0009 AC-3 BUG-001'` | 1/1 lulus |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi berhasil |
| `.blood/transport_test` | 5/5 lulus |
| `./scripts/session-test.sh` | 8/8 lulus |
| `./scripts/video-test.sh --main10` | 4/4 lulus, Main 10 PT 110, `yuv420p10le`, 128×96, Y=513 |
| `node scripts/browser-ipv4.mjs` | 30/30 lulus, ID `d52fe57c-9cb1-4369-8124-032d228f1679` |

Blood melaporkan nol tes gagal, dilewati atau ditolak. Blood memakai penyimpanan pengguna dan mengabaikan direktori lokal `.blood` sebagai ruang simpan. Saat pemeriksaan versi terpisah, Playwright gagal membuka kanal bawaan dengan kode 1 karena berkas program tidak tersedia. Skrip IPv4 memakai kanal `chromium` dan mencetak versi peramban saat mulai.

Skenario BUNDLE di Chromium memeriksa laporan audio dan video. Pada `wire/bundle`, penerima mencatat `audio=50` dan `reports=audio/video`. Kedua skenario `input` pada loopback dan alamat LAN komputer yang sama mencatat `pixels=AB`, `decoded=2` dan `INPUT 1`. Pengujian ini mencakup satu mesin IPv4. Tes Blood memeriksa perhitungan RTT, jarak waktu antarpanggilan dan pengulangan FIR.
