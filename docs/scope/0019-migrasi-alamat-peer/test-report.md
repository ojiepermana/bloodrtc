# Pengujian akhir 0019 · Lulus

Tester test19 Sol 6.2 medium menjalankan pengujian pada main di 9e779a3. Hanya laporan ulasan yang berubah sejak sumber 6bad4fc. macOS arm64, OpenSSL 3.5.10, Chromium 161.0.8219.4. Semua perintah di bawah keluar 0.

| Perintah | Hasil |
| --- | --- |
| `blood check` | Lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 128/128 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0019 --show-output` | 6/6 |
| `scripts/session-test.sh` | 11/11 termasuk cookie OpenSSL |
| `scripts/video-test.sh` | 19/19 |
| `node scripts/browser-ipv4.mjs --migration --release` | 2/2, ca6f2a5c-146e-4c9d-885a-57c88a683fcb |
| `node scripts/browser-ipv4.mjs --dual --release` | 4/4 pada loopback dan LAN, ec67c04d-546d-45b0-85a5-d620bf958f0e |
| `node scripts/browser-ipv4.mjs` | Pemimpin menjalankan 38/38 regresi pada sumber yang sama, 07d31381-15af-4f96-97b4-bcbc3e7a292d |

## Hasil sesuai [spesifikasi](../../specs/0019-migrasi-alamat-peer.md)

| Kriteria | Hasil |
| --- | --- |
| AC-1 | [Dua peer](../../../migration_tests.blood) bersaing sebelum DTLS. Hanya pemenang menerima RTP. Klien menerima ServerHello dan Certificate dalam satu record termasuk saat fragmen terbalik. [Server B](../../../scripts/session-test.sh) memverifikasi cookie, kedua pihak terhubung dan hanya B menerima video. |
| AC-2 | [Relay UDP](../../../scripts/browser-ipv4.mjs) menahan balasan balik. A masih membawa balasan kanal pertama. B menerima frame berikutnya hanya setelah balasan dilepas. |
| AC-3 | ClientHello dini, fragmen lintas alamat, 403, respons lama, penggunaan ulang alamat, penggusuran dan usia tepat 30.000 ms tidak memindahkan sesi. SRTCP dan data kanal dari alamat lama baru diterima setelah dikirim dari jalur aktif. |
| AC-4 | IPv4 ke IPv6 dan sebaliknya mempertahankan SSRC dan urutan RTP, empat paket sebelum dan empat sesudah. Setiap sesi mendekode merah dan biru, bertukar dua pesan dan menghasilkan satu Connected. |

Semua skenario wajib lulus. Pengujian memakai satu komputer. Migrasi memakai relay loopback pada sisi pengirim dan batas waktu calon memakai jam yang dipasok tes.
