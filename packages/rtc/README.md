# Streamly RTC 0.1.0

Paket pengirim dan penerima WebRTC Blood pada macOS arm64. Untuk memakai paket secara terpisah, salin direktori ini termasuk sumber native dan skrip. Mulai dengan Blood 0.0.23, Command Line Tools, Perl, CMake di PATH, curl dan shasum. Dari akar paket mandiri jalankan

```sh
./scripts/prepare-rtc.sh
blood check
blood test
blood run streamlyrtc.main
```

Skrip memeriksa SHA-256 tiga arsip dan memasang header, pustaka statis serta salinan lisensi ke `.rtc-deps` lokal. Siapkan ulang setelah berpindah mesin. Pustaka zlib berasal dari sistem. Skrip tidak memerlukan Python.

Untuk aplikasi anggota workspace yang sama, tambahkan `Dep { name: "streamlyrtc", allow_ffi: true }` ke `deps`. Berikan layanan `streamlyrtc.Rtc` seperti pada contoh sesi di bawah. Aplikasi memanggil `create`, mendaftarkan `defer streamlyrtc.release(move session)`, memberi tawaran dan alamat ke `answer`, lalu memanggil `poll` sampai terhubung. Kirim frame terenkode melalui `send_video`. Tunggu kanal input terbuka sebelum memanggil `send_text`. Tutup dengan `close`.

## Lisensi

[AGPL-3.0](LICENSE). Pengirim mengacu pada TailRTC karya Lewis Orton dari [TailRemote](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc). Sertakan pemberitahuan penyedia saat mendistribusikan hasil build.

| Penyedia | Salinan setelah penyiapan |
|---|---|
| OpenSSL 3.5.10 | `.rtc-deps/licenses/OpenSSL.txt` |
| libSRTP 2.8.3 | `.rtc-deps/licenses/libSRTP.txt` |
| usrsctp 0.9.5.0 | `.rtc-deps/licenses/usrsctp.md` |

## Koneksi Receiver IPv4

Untuk Viewer desktop, gunakan `create_desktop_receiver(ip)` agar H.264 level 4.2, Opus 48 kHz dan kanal input dinegosiasikan dalam satu koneksi. Panggil `take_receiver_audio(mut viewer)` setelah setiap poll untuk mengambil payload Opus terakhir yang sudah diautentikasi. Hasil kosong berarti belum ada paket baru. Decoder dan pemutaran berada di aplikasi.

Pakai alamat IPv4 yang dapat dijangkau kedua pemilik. Untuk dua proses pada satu Mac, gunakan `ipv4("127.0.0.1")`. Setiap proses menyediakan layanan `streamlyrtc.Rtc` dan menjalankan satu loop I/O.

1. Buat `viewer` dengan `create_receiver(ip)` untuk H.264 level 3.1 atau `create_receiver_1080p60(ip)` bila dekoder mendukung Constrained Baseline level 4.2. Daftarkan `defer streamlyrtc.release_receiver(move viewer)`. Kirim teks lengkap `receiver_offer(viewer)` ke pengirim.
2. Pada sesi pengirim baru, panggil `answer_receiver(mut sender, offer, ip)` dan jalankan `poll`. Kembalikan tawaran asli yang diterima bersama jawaban lengkap `receiver_answer(tx)` melalui signaling tepercaya. Aplikasi menjamin asal dan keutuhan keduanya. Jaga kerahasiaan SDP karena memuat kredensial ICE.
3. Di proses penerima, buat `tx` dengan `import_receiver_exchange(request, response)` memakai kedua teks yang dikembalikan pengirim. Dalam satu proses, gunakan transaksi langsung dari `answer_receiver`. Panggil `apply_receiver_answer(mut viewer, tx, receiver_answer(tx))`. Tawaran harus sama dengan tawaran tertunda. Jawaban yang sah hanya dapat diterapkan sekali dan fase masih `Bound`.
4. Panggil `start_receiver(mut viewer)` sekali. Jalankan `poll_receiver(mut viewer, 10)` terus, termasuk saat media diam. Periksa fase dengan `receiver_phase(viewer)`. Peristiwa `Connected` menandakan persetujuan aktif, identitas DTLS terverifikasi dan proteksi media siap.
5. Jika perlu kanal input, panggil `open_receiver_input(mut viewer)` sekali setelah `Connected`. Poll menunggu asosiasi SCTP lalu mengirim DCEP OPEN andal dan berurutan. Tunggu `ChannelOpened("input")` sesudah ACK sebelum memanggil `send_receiver_binary(mut viewer, bytes)`. Poll terus untuk mengirim antrean dan membaca balasan biner lewat `Message`. Pengirim memakai `send_binary`. Profil ini membatasi tiap pesan sampai 262144 byte dan antrean sampai 32 pesan serta 524288 byte. Tangani `NotReady`, `TooLarge`, dan `QueueFull` seperti pada sesi pengirim.
6. Panggil `take_receiver_frame(mut viewer)` ketika decoder siap. Terus jalankan `poll_receiver` selama menunggu decoder. Hasil `.Some(frame)` memindahkan satu `ReceivedFrame` ke aplikasi. Baca `frame.data` sebagai `Vec<u8>` Annex B dengan awalan `00 00 00 01` untuk setiap NAL. `frame.timestamp_90khz` menyimpan waktu RTP asli dalam `u32` dan `frame.keyframe` menandakan adanya IDR. Aplikasi memiliki byte tersebut hingga memindahkan atau melepasnya sesuai aturan Blood. Pembacaan berikutnya menghasilkan `.None` sampai ada gambar lengkap baru.
7. Untuk berhenti secara lokal, panggil `close_receiver(mut viewer)` pada fase mana pun. Pemilik menerima hasil `Complete` dan pemanggilan poll berikutnya mengembalikan kesalahan `Closed`. Jika transport gagal, poll mengembalikan `Disconnected` sekali. Penutupan membuang semua rakitan dan hasil yang masih di Receiver. Buat Receiver baru setelah reset kanal atau putusnya asosiasi.

Receiver menerima NAL tunggal, STAP-A dan FU-A dari pengirim H.264. Mulai pengiriman pada batas gambar. Tanpa penanda awal, hilangnya paket pertama pada awal sesi bisa luput. Receiver menunggu marker RTP, satu irisan gambar dan akhir setiap fragmen. Receiver membandingkan nomor urut dan waktu RTP dengan selisih modular maju di bawah setengah rentang. Waktu nol sah. Paket ganda dan lama diabaikan.

Sesudah autentikasi, Receiver dapat menunggu celah hingga 500 ms. Antrean memuat maksimal 63 paket di depan urutan berikutnya, 256 KiB payload dan empat waktu RTP. Satu rakitan terpisah menampung 2048 paket dan 4 MiB termasuk awalan. Usia gambar dihitung sejak kedatangan pertama, termasuk waktu menunggu. Saat antrean meluap, Receiver melepas isinya dan rakitan aktif. Saat celah kedaluwarsa, Receiver melewati bagian yang meragukan sampai marker dan melanjutkan dari paket berurutan sesudahnya. Satu hasil lengkap terbaru mengganti hasil yang belum diambil dan kedaluwarsa 500 ms sejak selesai. Kedatangan paket, poll, pengambilan dan pembacaan statistik memeriksa usia dengan jam monoton.

`receiver_video_stats(mut viewer)` membaca `ReceiverVideoStats` tanpa mengambil gambar. `queued_packets`, `queued_bytes` dan `queued_timestamps` mengukur isi antrean. `assembling` menandai rakitan aktif dan `ready` berisi waktu RTP hasil lengkap yang tersedia. Penghitung per gambar membedakan tenggat (`expired`), kapasitas (`capacity`), penggantian hasil (`replaced`), isi rusak (`invalid`) dan gambar terputus (`incomplete`). Sesi baru dimulai dengan antrean kosong dan semua penghitung nol.

Viewer menawarkan H.264 PT 96 dengan Generic NACK, PLI dan RTX PT 97 (`apt=96`). Jawaban dengan RTX harus memasangkan dua SSRC berbeda dan bukan nol melalui FID. Viewer juga menerima jawaban kanonis 0035 dengan PLI saja.

Jika RTX disepakati, poll meminta tiap nomor hilang yang masih berguna sekali melalui NACK dalam paket gabungan RR dan SDES. Kiriman yang tertunda dicoba lagi selama celah masih aktif. Paket asli yang menyusul dan RTX berbagi antrean dan tenggat 500 ms. Salinan pertama yang sah mengisi celah. `initial_loss` menghitung nomor paket yang sempat hilang, `rtx_recovered` menghitung nomor yang diisi RTX dan `residual_loss` menghitung nomor yang tetap hilang saat dilewati. Selama masih menunggu, celah aktif belum masuk `residual_loss`.

Poll mengirim Receiver Report melalui SRTCP sesudah paket RTP asli pertama dan setiap 500 ms bila ada paket asli baru. Laporan menyertakan kehilangan, urutan tertinggi, jitter 90 kHz dan waktu sejak Sender Report terakhir dari sumber video. Paket RTX tidak mengubah perhitungan ini.

Jika perakitan gagal, kapasitas terlampaui atau antrean paket melewati tenggat, poll meminta IDR lewat PLI dan mengulang paling cepat setiap 500 ms sampai IDR utuh yang lebih baru selesai dirakit. Celah yang masih bisa diurutkan serta hasil lengkap yang terganti atau kedaluwarsa saat menunggu decoder tidak memicu PLI. Pengirim dapat merespons peristiwa `RequestKeyframe` dengan IDR berikutnya.

Contoh klien eksternal tersedia di `scripts/package-test.sh`. Dari akar workspace, jalankan `./scripts/receiver-test.sh` setelah menyiapkan dependensi. Dua proses Blood memakai direktori sementara privat untuk signaling. Pengirim mengirim satu paket SRTP H.264 melalui UDP dan memeriksa laporan SRTCP dari Receiver.

### Hitungan gambar per sesi

Anda bisa membaca statistik sebelum menutup Receiver. `received` menghitung waktu RTP berbeda ketika perakitan berurutan mencapai gambar, termasuk gambar yang langsung dibuang. Paket yang masih menunggu memakai `queued_timestamps`. Gambar yang seluruh paketnya hilang hanya dapat diketahui dengan mencocokkan catatan pengirim. `completed` menghitung gambar yang berhasil dirakit, `taken` menghitung pengambilan melalui `take_receiver_frame`. Satu gambar lengkap dapat diambil, diganti (`replaced`), habis masa tunggunya (`expired_ready`) atau masih tersedia (`ready`). `expired_ready` termasuk dalam `expired`. Penghitung paket seperti `initial_loss`, `residual_loss` dan `rtx_recovered` memiliki satuan paket. Penutupan membersihkan statistik sesi.

## Revisi Git mandiri pada macOS arm64

Blood 0.0.23 memeriksa hash seluruh isi dependensi. Untuk uji lokal, mulai di repo Git sementara berisi sumber paket ini saja. Jalankan penyiapan dan tes di atas dari cache kosong. Tambahkan hasil build baru ke revisi sementara sebelum aplikasi membuat lock.

```sh
git add -f .rtc-deps/include .rtc-deps/lib .rtc-deps/licenses
git commit -m "Prepare local macOS dependency"
git rev-parse HEAD
```

Kunci SHA lengkap tersebut pada kedua konsumen dengan `.Git`, `allow_ffi: true` untuk transport dan `caps: [.Stdio]` untuk demo streamlyrtc.main. Untuk repo yang menyimpan paket di packages/rtc, tambahkan `path: "packages/rtc"`. Cache hasil fetch harus tetap utuh. Snapshot berisi pustaka khusus mesin uji dan tidak diterbitkan. Untuk kembali ke revisi sebelumnya, pulihkan pasangan package.blood dan package.lock milik konsumen lalu jalankan `blood check` dan ulangi build dengan `--frozen`. Driver uji pengirim berjalan sebagai anggota workspace tersendiri karena hanya aplikasi utama boleh memasang std.sys.Host.
