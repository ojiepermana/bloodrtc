# Verifikasi 0029 pada macOS arm64

Astra menyusun [spesifikasi](../../specs/0029-koneksi-ipv4-terlindungi-untuk-receiver.md) setelah inspeksi arsitektur Astra dan pemeriksaan silang Sol. Sol mengimplementasikan transport dan tes sebagai tugas terkoordinasi. Verifikasi memakai Blood 0.0.23 dan macOS 27.3.1 pada basis `da6338e`. Seluruh perintah di tabel keluar dengan kode 0.

| Kriteria | Perintah | Bukti |
|---|---|---|
| AC-1, AC-2 | `scripts/receiver-test.sh` | Dua proses Blood di loopback mengumumkan Connected satu kali per sisi. Hanya pasangan SDP melewati direktori privat. |
| AC-3 | `scripts/receiver-test.sh` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` | Pengirim mengirim satu paket video. Receiver memeriksa isi hasil SRTP dan mengembalikan satu RR lewat SRTCP. Paket dini, asing, rusak, duplikat, PT dan SSRC yang salah tidak menambah hitungan. Paket baru diterima sesudahnya. |
| AC-2, AC-4 | `scripts/session-test.sh` | 18 lulus. Sidik salah menghasilkan satu IdentityMismatch. Penutupan lokal idempoten dan kedua port dapat diikat kembali pada empat fase. |
| AC-4 | Klien eksternal sementara berbasis `scripts/package-test.sh` | Kedua pemilik tetap Connected melewati 32 detik dengan poll berkala. Setelah poll pengirim dihentikan, Receiver mendapat ConsentExpired lalu Closed. |
| AC-5 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `scripts/package-test.sh` | Workspace dan paket mandiri masing masing lulus 149 tes. Klien eksternal lulus. |
| AC-5 | `node scripts/browser-ipv4.mjs --host --release` dan `node scripts/browser-ipv4.mjs` | Dua kasus Host dan 38 skenario pengirim lulus di Chromium 161.0.8219.4. |
| AC-2, AC-3 | [Uji penyedia native](../../../README.md) dengan `cc -std=c11 -Wall -Wextra -Werror` | Vektor SRTP dan SRTCP, kegagalan pemasangan konteks kedua dan ketiga serta pemulihan DTLS lulus. |

Uji identitas awal menganggap pengirim selalu menunggu verifikasi Receiver. Pengirim dapat memverifikasi sertifikat lebih dahulu. Tes kini memeriksa akhir Receiver dan pelepasan port secara langsung. Selama dua proses pengujian bersamaan, satu eksekusi tes kanal lama 0015 AC-3 gagal. Eksekusi terpisah lulus. Penyebab kegagalan sesaat belum dipastikan. Tidak ada perubahan pada tes kanal itu.

Setelah ulasan pertama, Sol menambahkan pengujian penolakan 403 selama nominasi, peran ICE, SSRC pelapor dan batas padding RTP serta memperjelas komentar asal transaksi. Pemeriksaan ulang mencakup paket sah setelah penolakan dan pengikatan ulang port. Regresi browser pada tahap pengembangan mendahului penyederhanaan kondisi SSRC pelapor. Tes akhir mengulang regresi itu pada pohon yang diulas.

Setelah ulasan kedua, Receiver memeriksa SSRC tiap RR di dalam datagram gabungan. Pengujian SR diikuti RR dengan pelapor berbeda dan pelapor yang cocok lulus. Komentar tenggat ICE kini membedakan kedua peran. Verifikasi ulang lulus 149 tes workspace, 149 tes paket, 18 tes sesi, dua proses dan penyedia native.
