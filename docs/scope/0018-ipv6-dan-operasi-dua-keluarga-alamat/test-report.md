# Hasil uji 0018

Tester test18 (Sol 6.2 medium menurut metadata Codex) menguji main di `2d10c9175115f5a591b7b93c91652c46350ef6f6` terhadap `7a88848`. Sidik sumber `ba792dc7b0de3c91ada637b4a1f9a6b98fccaa622f20318e7960831543d88bcd`. Lingkungan macOS 27.3.1 arm64, Blood 0.0.23, Node 26.15.1, Chromium 161.0.8219.4.

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `blood check` | 0 | Lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 122 dari 122 |
| `blood lint` | 0 | Saran lama tentang ukuran VideoFrame, 72 byte |
| `scripts/session-test.sh` | 0 | 10 dari 10 |
| `scripts/video-test.sh` | 0 | 19 dari 19 |
| `node scripts/browser-ipv4.mjs --dual --release` | 0 | 4 dari 4, ID `589b1a75-8867-46ba-a173-8603bb3ad20a` |
| `node scripts/browser-ipv4.mjs` | 0 | Pemimpin menjalankan 38 dari 38 regresi IPv4, ID `168a4bce-f7eb-4c24-b972-9f971955454a` |

## Hasil menurut [spesifikasi 0018](../../specs/0018-ipv6-dan-operasi-dua-keluarga-alamat.md)

* **AC-1.** [Satu sesi](../../../ice_tests.blood) mengirim pemeriksaan UDP IPv4 dan IPv6 dari port yang sama. [Chromium](../../../scripts/browser-ipv4.mjs) menerima dua kandidat dalam jawaban yang diperiksa sebelum pilihan dibatasi ke satu keluarga. Empat sesi terpisah memakai IPv4 dan IPv6 pada loopback serta alamat LAN satu komputer. Statistik cocok dengan alamat dan port yang dipilih. Tiap sesi menampilkan dua gambar AB, bertukar input dan melepaskan port.
* **AC-2.** Alamat terpetakan menyatu dengan IPv4 pada port 5000. Port 5001 tetap terpisah. Balasan dari port berbeda menyisakan dua transaksi. Balasan yang cocok mengonfirmasi sesi.
* **AC-3.** [Simulasi bind](../../../scripts/session-test.sh) membuktikan urutan IPv6 lalu IPv4. Daftar IPv6 saja menghasilkan NoAddress. Percobaan ulang di port yang sama menyisakan satu kandidat IPv4 lokal dan satu remote. Dua kegagalan menghasilkan Io.
* **AC-4.** [Penerima UDP](../../../sdp_tests.blood) pertama sampai keenam belas menerima pemeriksaan. Penerima ketujuh belas tidak menerima paket. Duplikat, nama, multicast, TCP, komponen lain dan port tidak sah tidak memakai kuota. Inspeksi mengonfirmasi penggunaan parser numerik tanpa resolver dan tanpa API untuk menambah kandidat belakangan.

Semua skenario yang dijalankan lulus. Pengujian tidak melibatkan dua perangkat fisik atau sistem operasi khusus IPv4.
