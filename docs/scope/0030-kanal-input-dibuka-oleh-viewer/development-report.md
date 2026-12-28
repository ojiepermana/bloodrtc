# Verifikasi kanal input 0030

Astra memverifikasi implementasi Sol pada macOS 27.3.1 arm64 dengan Blood 0.0.23 di atas aea741e. Subagen Sol terpisah memperbaiki [BUG-001](bugs/BUG-001.md) pada tes. Developer mengulang 158 tes dan tiga putaran 9 tes scope tanpa cache. Satu commit ditunda hingga semua tahap selesai sesuai permintaan pengguna.

| Kriteria | Perintah | Hasil teramati | Exit |
|---|---|---|---|
| AC-1 sampai AC-5 | `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` | Workspace valid, 159/159 termasuk 10 tes 0030. Satu OPEN reliable ordered pada SID 0, ACK salah dan dini diabaikan, batas 262144 byte diterima, 262145 ditolak. Reset membuang antrean. Host menolak kanal lain dan Viewer menolak nomor berbeda. | 0 |
| AC-3 | `scripts/session-test.sh` | 19/19. Kedua port bebas saat tutup sebelum OPEN, sebelum ACK dan dengan satu pesan tertunda. | 0 |
| AC-4 | `tests/e2e/input-macos.sh` | Dua biner Blood. Viewer menolak 256 sebelum tawaran. Host applied 17, Viewer confirmed 17, Host applied 42, Viewer confirmed 42. Hanya SDP melewati direktori privat. | 0 |
| AC-5 | `scripts/receiver-test.sh` dan `scripts/package-test.sh` | Connected sekali per sisi, satu SRTP dan satu SRTCP, 156/156 tes paket serta klien eksternal lulus. | 0 |
| AC-5 | `cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/sctp_test.c -Lpackages/rtc/.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test` dengan keluaran di direktori sementara, lalu jalankan biner | 11 kelompok SCTP lulus. | 0 |
| AC-5 | `node scripts/browser-ipv4.mjs --host --release` | 2/2 pada Chromium 161.0.8219.4. Piksel AB, pong:17 dan penolakan wrongChannel tanpa balasan, kedua port bebas. ID 40d7ddcf-fb38-4162-b03f-cf82855eb6df. | 0 |
| AC-5 | `node scripts/browser-ipv4.mjs` | 38/38 termasuk pencabutan dan kedaluwarsa izin. ID c04d4fc3-8520-4af4-8de6-5c5255622663. | 0 |

Sesi Viewer dibatasi pada loopback IPv4 satu Mac. Belum ada perakitan video atau kendali input sistem.

Setelah ulasan pertama, Sol menambahkan tes ACK yang tertahan karena celah TSN. Tes lulus 20 kali dan gagal pada salinan sementara tanpa pemeriksaan Rtc.buffered. Astra menyelaraskan jumlah spesifikasi dan mengulang seluruh rangkaian pada tabel.
