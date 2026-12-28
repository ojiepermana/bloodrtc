# bloodrtc 0.1.0

Paket pengirim WebRTC Blood pada macOS. Untuk memakai paket secara terpisah, salin direktori ini termasuk sumber native dan skrip. Mulai dengan Blood 0.0.23, Command Line Tools, Perl, CMake di PATH, curl dan shasum. Dari akar paket mandiri jalankan

```sh
./scripts/prepare-rtc.sh
blood check
blood test
blood run bloodrtc.main
```

Skrip memeriksa SHA-256 tiga arsip dan memasang header, pustaka statis serta salinan lisensi ke `.rtc-deps` lokal. Siapkan ulang setelah berpindah mesin. Pustaka zlib berasal dari sistem. Skrip tidak memerlukan Python.

Untuk aplikasi anggota workspace yang sama, tambahkan `Dep { name: "bloodrtc", allow_ffi: true }` ke `deps`. Berikan layanan `bloodrtc.Rtc` seperti pada [contoh sesi](probe.blood). Aplikasi memanggil `create`, mendaftarkan `defer bloodrtc.release(move session)`, memberi tawaran dan alamat ke `answer`, lalu memanggil `poll` sampai terhubung. Kirim frame terenkode melalui `send_video`. Tunggu kanal input terbuka sebelum memanggil `send_text`. Tutup dengan `close`.

## Lisensi

[AGPL-3.0](LICENSE). Pengirim mengacu pada TailRTC karya Lewis Orton dari [TailRemote](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc). Sertakan pemberitahuan penyedia saat mendistribusikan hasil build.

| Penyedia | Salinan setelah penyiapan |
|---|---|
| OpenSSL 3.5.10 | `.rtc-deps/licenses/OpenSSL.txt` |
| libSRTP 2.8.3 | `.rtc-deps/licenses/libSRTP.txt` |
| usrsctp 0.9.5.0 | `.rtc-deps/licenses/usrsctp.md` |

## Negosiasi Receiver IPv4

Dalam satu proses tepercaya, panggil `create_receiver(ip)` dan daftarkan `defer bloodrtc.release_receiver(move viewer)`. Teruskan hasil `receiver_offer(viewer)` ke `answer_receiver(mut sender, offer, ip)` pada sesi pengirim baru. Simpan transaksi yang dikembalikan bersama teks `receiver_answer(tx)`. Jangan mencatat keduanya karena memuat kredensial ICE.

`apply_receiver_answer(mut viewer, tx, sdp)` menerima jawaban lengkap dari pasangan Blood sekali saja. Jika teks atau transaksi keliru, coba lagi dengan pasangan asli. Hasilnya memuat H.264 dan batas SCTP. Tahap ini belum membuka koneksi Receiver atau kanal data. Contoh klien tersedia di `scripts/package-test.sh` pada workspace RTC.
