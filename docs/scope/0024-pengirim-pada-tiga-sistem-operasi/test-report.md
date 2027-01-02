# Uji akhir 0024 pada macOS

Lulus untuk cakupan macOS di `b54042f773c7fa47b68f4a6708294afa70318420`. Semua perintah keluar 0 pada percobaan pertama. Kegagalan pertama nihil. Tidak ada kasus terlewat dalam rangkaian yang dijalankan. Eksekusi Linux dan Windows ditunda. Penerimaan lintas sistem tetap terbuka.

macOS 27.3.1 (26C91), Darwin 27.3.0, Apple M4 Pro arm64, blood 0.0.23 (#d1b78d0b, store vintage #ce5d0f30), Apple Clang 21.0.0, Node.js v26.15.1, OpenSSL 3.5.10, libSRTP 2.8.3, Chromium 161.0.8219.4. Probe browser memakai mode release.

| Perintah | Keluar | Hasil |
| --- | --- | --- |
| `blood check` | 0 | Paket valid |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 139/139 |
| `sh scripts/session-test.sh` | 0 | 15/15 |
| `STREAMLY_REAL_SUSPEND=1 sh scripts/video-test.sh --main10` | 0 | 26/26, PT 110 yuv420p10le 128 × 96 Y=513 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o /tmp/rtc24mac.gRN5CbKB/native-test` | 0 | Kompilasi sukses |
| `/tmp/rtc24mac.gRN5CbKB/native-test` | 0 | 5 PASS |
| `node --test scripts/platform-evidence.test.mjs` | 0 | 1/1, satu contoh valid dan delapan variasi ditolak |
| `node scripts/browser-ipv4.mjs --platform --release` | 0 | 6/6, run_id `8f8b5c27-de4f-4237-8f83-942d0249c502` |
| `node scripts/browser-ipv4.mjs --migration --release` | 0 | 2/2, run_id `74613105-c558-40de-8576-c308be9ec5a2` |
| `node scripts/browser-ipv4.mjs --dual --release` | 0 | 4/4, run_id `7c70354e-67aa-40ab-bea1-b67a732d3294` |
| `node scripts/browser-ipv4.mjs --release` | 0 | 38/38, run_id `c0108215-6200-4482-a3f8-10e47fe72c2b` |

AC-1 dan AC-4. Enam siklus loopback IPv4 dalam satu proses. Empat sesi media memakai dua peran DTLS. Setiap sesi mendekode AB, bertukar input dan balasan, menerima 50 paket Opus serta laporan audio dan video. Laju berubah dari 4.000.000 ke 900.000 bit/detik selama sesi. Puncak nada 1007,8125 Hz dengan 34, 37, 37 dan 37 sampel. Enam kali deskriptor 3/3 dan pengikatan ulang UDP4 berhasil. Sesi berikutnya berhasil setelah penutupan dari callback dan kegagalan identitas.

AC-2. Peer terkontrol memeriksa H.264, H.265 Main dan Main10 pada kedua peran DTLS. Dekode Main10 diperiksa terpisah.

AC-3. Migrasi dua arah mempertahankan urutan RTP, empat paket sebelum dan empat sesudah. Jalur IPv4 dan IPv6 memakai loopback serta alamat antarmuka LAN pada satu host. Fixture memeriksa fallback IPv4, filter Tailscale sintetis, interupsi, bangun dari tunggu dan perubahan kalender. Penjadwal sesi ditahan 31 detik dengan jam media beku, izin berakhir tanpa kiriman tertunda. Tidur fisik serta transit antarhost di luar bukti ini.

AC-5. Catatan runtime platform menyimpan enam siklus, versi penyedia, revisi, jaringan dan hasil. Tabel di atas menyimpan identitas hasil dan ringkasan log lokal.
