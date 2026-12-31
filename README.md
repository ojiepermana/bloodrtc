# bloodrtc

**bloodrtc** adalah proyek untuk menulis ulang [TailRTC](tailrtc/README.md) dari C11 ke Blood. Mesin WebRTC ini mengirim video dan audio desktop ke browser serta menerima input pengguna melalui DataChannel.

> **Sumber asli dan kredit**
>
> [Lewis Orton](https://lewiso.com/about) mengembangkan TailRTC sebagai bagian dari [LewisOrton/tailremote](https://github.com/LewisOrton/tailremote). Proyek bloodrtc mengacu pada [kode sumber TailRTC di commit `1ee59df1`](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc) yang dirilis dengan lisensi [GNU AGPL-3.0](LICENSE).

**Sesi pertama.** [Scope 0002](docs/scope/0002-video-dan-input-dalam-satu-sesi-ipv4.md) menghubungkan satu pengirim Blood dengan satu browser melalui IPv4. Pengirim menerima penawaran SDP, mengirim H.264 dan dapat membalas pesan pada kanal `input` melalui port UDP yang sama. Pemulihan paket dan perluasan platform mengikuti [urutan pengembangan](docs/scope/index.md).

**Negosiasi media.** [Scope 0003](docs/scope/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) menambahkan [jawaban SDP](packages/rtc/sdp.blood) untuk video, Opus dan DataChannel pada satu transport. Posisi setiap bagian mengikuti tawaran, termasuk bagian yang ditolak dengan port nol. Urutan MID di BUNDLE menentukan pemilik kandidat. Audio berport nol dengan `bundle-only` tetap bisa diterima jika MID ada di grup.

**Proteksi transport.** [Scope 0005](docs/scope/0005-identitas-peer-dan-proteksi-transport.md) mengikat sertifikat peer pada sidik SHA-256 dari SDP. Video dan Opus memakai SRTP, laporan kontrol memakai SRTCP, dan DataChannel membawa pesan SCTP melalui DTLS 1.2.

## Gateway Linux

Bangun [Gateway](apps/gateway/README.md) beserta dashboard WebAssembly di Linux. Untuk server Intel/AMD, jalankan `./apps/gateway/build.sh --target linux-x86_64` dan salin hanya `dist/linux-x86_64/gateway`. Untuk ARM64, gunakan `--target linux-arm64`. Kedua biner memakai musl dan OpenSSL statis sehingga tidak bergantung pada glibc di server. Jalankan `./gateway install` untuk memasang dan mengaktifkan service systemd saat boot, atau `./gateway` untuk mode manual dari direktori yang dapat ditulis. Installer meminta email dan kata sandi admin pertama. Saat mulai, gateway memilih IP LAN serta membuat sertifikat TLS dan kunci privat jika belum tersedia. Dashboard dan viewer disajikan langsung dari biner. Untuk akses dari luar, teruskan satu nomor port TCP dan UDP ke gateway Linux.

## Workspace macOS

[Host](apps/desktop/host/README.md) menggunakan API publik [bloodrtc](packages/rtc/README.md). Jalankan perintah dari akar workspace. Untuk menguji paket tanpa anggota lain lalu menjalankan konsumen eksternal, gunakan `./scripts/package-test.sh` setelah penyiapan native. Untuk membandingkan dua revisi, `node scripts/measure.mjs REV_A REV_B` memilih paket pada setiap revisi dan memakai driver saat ini. Lihat [syarat pengukuran](docs/scope/0026-pengukuran-kinerja-sesi/development-report.md).

## Menjalankan sesi IPv4

Lingkungan uji awal memakai macOS arm64 dengan Blood 0.0.23, Command Line Tools, Perl, CMake di PATH, `curl` dan `shasum`. [Skrip penyiapan](scripts/prepare-rtc.sh) memeriksa SHA-256 arsip sumber dan membangun OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0 di `packages/rtc/.rtc-deps/`. Lisensi masing-masing ikut disimpan di `packages/rtc/.rtc-deps/licenses/`. Jalankan dari akar repositori.

```sh
./scripts/prepare-rtc.sh
blood check
blood test
./tests/e2e/input-macos.sh
./scripts/session-test.sh
./scripts/video-test.sh
```

[Viewer](apps/desktop/viewer/README.md) membuka kanal `input` lewat [Receiver IPv4](packages/rtc/README.md#koneksi-receiver-ipv4) setelah `Connected`. Uji `input-macos.sh` menjalankan Host dan Viewer sebagai dua proses Blood tanpa Python. Hanya SDP melewati direktori privat sementara. Viewer memeriksa gambar H.264 awal sebelum mengirim pilihan. Dalam dua sesi loopback terpisah, Host menerapkan pilihan 17 dan 42. Viewer mencocokkan balasan dan byte H.264 gambar lanjutan biru lalu hijau melalui `take_receiver_frame`. Uji ini memeriksa data terenkode tanpa dekode.

Jalankan `./tests/e2e/viewer-macos.sh` untuk menguji [pemulihan gambar](docs/specs/0035-laporan-rtcp-dan-pemulihan-gambar.md). Dalam skenario pemulihan, Host menunggu permintaan keyframe dari Viewer sebelum mengirim gambar pilihan. Gunakan Host dan Viewer dari revisi yang sama karena pasangan Blood sekarang menyepakati `nack pli` untuk H.264.

Untuk [menguji pemisahan tiga paket](docs/specs/0039-uji-pemisahan-rtc-host-dan-viewer.md), jalankan `./tests/e2e/split-macos.sh` pada macOS arm64 dalam sesi grafis dengan izin perekaman layar, akses unduhan, Blood 0.0.23 dan alat native di atas. Uji ini menyiapkan dependensi dari awal lalu membangun kedua aplikasi terhadap revisi Git lokal yang sama. Uji diulang dengan RTC di akar repo dan di subdirektori. Semua repo uji bersifat sementara. [Petunjuk RTC](packages/rtc/README.md#revisi-git-mandiri-pada-macos-arm64), [Host](apps/desktop/host/README.md#build-mandiri-pada-macos-arm64) dan [Viewer](apps/desktop/viewer/README.md#build-mandiri-pada-macos-arm64) menjelaskan cara mengulangnya sendiri.

Untuk mencoba [sesi desktop macOS](docs/specs/0033-sesi-desktop-macos-tanpa-python.md), jalankan `./tests/e2e/desktop-macos.sh` dari sesi grafis. ScreenCaptureKit menangkap satu jendela uji milik Host. VideoToolbox mengodekan gambar bergerak menjadi H.264. Viewer membaca penanda gerak lalu mencocokkan angka pada gambar dengan balasan kanal `input`. Perintah `./tests/e2e/desktop-clean-macos.sh` membangun ulang dependensi native dan kedua aplikasi di direktori sementara. Gunakan CMake native di PATH.

Uji browser memerlukan Node.js, npm dan `uv`. Uji pengirim lengkap juga memerlukan antarmuka LAN IPv4 aktif. Opsi `--browser` menyiapkan Playwright, Chromium dan FFmpeg secara lokal. Uji menggunakan dua gambar sintetis dan tidak menangkap layar.

```sh
./scripts/prepare-rtc.sh --browser
node scripts/browser-ipv4.mjs --host
node scripts/browser-ipv4.mjs
```

[Program uji Blood](tools/probes/probe.blood) memperlihatkan pemakaian [API sesi](packages/rtc/session.blood). Buat sesi dengan `create`, pasang `defer release(move session)` dan panggil `answer` dengan tawaran tepercaya serta alamat lokal. Terus panggil `poll` dari satu pemilik I/O, termasuk saat aplikasi sedang diam. Peristiwa `Connected` menandai kesiapan transport untuk video yang diizinkan. Periksa `stats(session)?.datachannel_open` sebelum membalas dengan `send_text`. Panggil `close` untuk melepaskan port.

Aplikasi bertanggung jawab atas keaslian signaling dan izin menjalankan perintah desktop. Uji LAN di satu komputer menggunakan alamat antarmuka LAN setempat. Pengujian lintas perangkat memerlukan penerima kedua.

## Menggunakan IPv4 dan IPv6

Dalam blok `provide { Rtc }`, gunakan `ip_address(text)?` untuk IP numerik atau pilih `ipv4` dan `ipv6` jika keluarga alamat sudah diketahui. Misalnya, `answer(mut session, offer, [ipv6("::1")?, ipv4("127.0.0.1")?])?` menawarkan kedua alamat loopback pada port yang sama bila sistem mendukungnya. Untuk LAN, berikan alamat antarmuka yang tersedia dan dapat dijangkau peer.

[Mesin sesi](packages/rtc/address.blood) memakai paling banyak 16 alamat lokal unik sesuai urutan masukan. IPv4 dan bentuk terpetakan seperti `::ffff:127.0.0.1` dihitung sekali. Jika bind dua keluarga gagal, sesi mencoba IPv4 dan mengabaikan kandidat IPv6. Bila tidak ada alamat lokal yang sesuai, Anda bisa mengulangi `answer` pada sesi yang sama setelah menerima `NoAddress`. Alamat link local IPv6 yang memerlukan identitas antarmuka dan nama mDNS tidak didukung.

Setelah penyiapan browser, `node scripts/browser-ipv4.mjs --dual` menguji video dan input lewat loopback serta alamat LAN di satu komputer. Uji ini membutuhkan kedua keluarga alamat. `scripts/session-test.sh` menyimulasikan kegagalan bind secara terpisah.

## Mengubah sesi aktif

Saat fase `Connected`, panggil `renegotiate(mut session, offer, local_ips)?` pada pemilik I/O yang menjalankan `poll`. Kirim `Answer.sdp` baru lewat signaling tepercaya. Periksa kembali `negotiated` untuk PT dan stereo Opus, izin kirim video serta batas pesan. Saat video kembali aktif, tanggapi `RequestKeyframe`. Kanal dan port tetap sama. Bagian DataChannel baru pada sesi tanpa SCTP mendapat port nol.

`Busy` dapat berarti ada pesan yang melebihi batas baru dan masih menunggu konfirmasi. Lanjutkan `poll`, lalu coba lagi. `IncompatibleOffer` menandai perubahan seperti PT video atau kredensial ICE baru. Jika revisi gagal, versi jawaban dan konfigurasi lama tetap berlaku. Jika pengiriman jawaban yang sudah diterbitkan gagal dan kedua sisi tidak dapat diselaraskan, tutup sesi.

## Membatasi alamat peer

Secara bawaan, sesi menerima LAN dan loopback. Untuk membatasi peer, gunakan `Config { tailscale_only: true }` saat membuat sesi atau panggil `set_tailscale_only(mut session, true)?` sebelum `answer`. Pemilik sesi dapat mengganti pilihan selama fase `Bound`, termasuk setelah tawaran gagal divalidasi. Setelah jawaban berhasil, setter menghasilkan `WrongState`. Buat sesi baru untuk mengubah pilihan.

[Filter alamat](docs/specs/0020-pembatasan-alamat-tailscale.md) menerima IPv4 `100.64.0.0/10`, termasuk bentuk terpetakan seperti `::ffff:100.64.0.1`, dan IPv6 `fd7a:115c:a1e0::/48`. Anda tetap memilih alamat lokal untuk SDP. Filter berlaku pada kandidat, pemeriksaan ICE, datagram masuk dan migrasi. Jika semua kandidat tersaring, sesi menunggu peer yang diizinkan atau penutupan oleh aplikasi. Jika peer aktif berhenti menanggapi pemeriksaan, persetujuan tetap kedaluwarsa.

Rentang `100.64.0.0/10` juga dipakai di luar Tailscale. Alamat yang lolos tidak membuktikan keanggotaan jaringan Anda. Sesi tetap memeriksa sidik sertifikat dari SDP. Aplikasi bertanggung jawab atas keaslian signaling dan izin kendali desktop.

## Memilih kanal balasan

Setelah `Connected`, `stats(session)?.sctp_connected` menunjukkan apakah asosiasi pesan sudah siap. Peer dapat membuka beberapa kanal. Aplikasi menerima `ChannelOpened(label)` sekali per pembukaan setelah konfirmasi masuk antrean. Label peka terhadap huruf besar kecil.

Kanal `mouse` dapat mengirim pesan masuk meskipun `send_text` masih menghasilkan `NotReady`. [Mesin](packages/rtc/datachannel.blood) memilih kanal pertama selain `mouse`. Ketika `input` terbuka, balasan berikutnya memakai kanal itu. Jika peer menutup kanal terpilih, tunggu pembukaan baru. Ketika asosiasi berakhir, kedua penanda data menjadi salah dan video dapat terus berjalan.

## Mengirim teks dan biner

Gunakan [`send_text(mut session, "é")` atau `send_binary(mut session, [0u8, 255, 0])`](packages/rtc/datachannel.blood). Keduanya menerima pesan kosong. Saat panggilan berhasil, sesi sudah menyalin isi dan mencatat kanal tujuan. Anda bisa langsung memakai ulang buffer. Terus panggil `poll` untuk mengirim antrean. Keberhasilan panggilan belum menjamin peer menerima pesan.

Batas keluar ada di `negotiated.peer_max_message_size`. Tanpa atribut ukuran pada tawaran DataChannel, batasnya 65.536 byte. Nilai nol atau di atas 262.144 memakai batas lokal 262.144 byte. Teks dihitung dalam byte UTF-8. Aplikasi menerima satu `Message(bytes)` per pesan utuh, termasuk nol byte untuk pesan kosong. Jika Anda membutuhkan jenis pesan saat menerima, sepakati formatnya dengan peer.

* `TooLarge` berarti ukuran melebihi batas. Perkecil pesan sebelum mencoba lagi.
* `NotReady` berarti sesi atau kanal belum siap membalas.
* `QueueFull` berarti pesan tidak muat dalam 32 entri atau 524.288 byte antrean. Coba lagi setelah `poll` memajukan pengiriman. Pesan kosong tetap memakai satu entri.
* `Closed` berarti sesi sudah mulai ditutup.

Untuk menguji [pertukaran pesan](docs/specs/0016-pesan-teks-dan-biner.md) saja setelah menyiapkan browser, jalankan `node scripts/browser-ipv4.mjs --messages`.

## Pemulihan dan urutan pesan

Terus panggil `poll` selama sesi aktif agar [SCTP](packages/rtc/native/sctp.c) dapat memproses konfirmasi dan mengirim ulang fragmen yang hilang. Jika ruang penerima habis, pengirim membatasi penjajakan hingga satu fragmen. Anda tidak perlu mengantrekan pesan yang sama lagi. Penutupan sesi dapat membatalkan kiriman yang belum dikonfirmasi.

Urutan berlaku per kanal. Misalnya, klik pada `input` dapat tiba sebelum gerakan yang hilang pada `mouse`. Setelah peer melewati data melalui `FORWARD-TSN` yang disepakati, aplikasi hanya menerima pesan yang utuh. [Uji paket](packages/rtc/scripts/sctp_test.c) memeriksa celah, duplikat dan pembukaan kembali ruang penerima. [Uji dua sesi](scripts/video-test.sh) menghilangkan satu fragmen dan memeriksa urutan panggilan balik.

## Mengirim dari beberapa tugas

Setelah `answer` berhasil, buat `let p = producer(session)?` dan pasang `defer Producer.release(move p)`. Tugas pekerja dapat meminjam [Producer](packages/rtc/producer.blood) yang sama untuk memanggil `p.send_video(frame)`, `p.send_audio(opus, timestamp)`, `p.send_text(text)`, `p.send_binary(data)`, `p.set_bitrate_limits(min, max)` dan `p.stats()`. Pemilik harus terus memanggil `poll` atau `poll_with` sampai semua pekerja selesai atau sesi ditutup. Panggilan pekerja menunggu hasil penerimaan oleh pemilik. Pengiriman ke peer bisa terjadi kemudian.

Gunakan fungsi sesi langsung pada thread pemilik, termasuk di callback. Menunggu hasil dari `Producer` pada thread itu dapat menghentikan pemrosesan. Di dalam callback, permintaan lewat `Producer` ditolak. Ketika sesi ditutup, permintaan yang masih menunggu penerimaan menghasilkan `Closed`.

Dalam satu putaran, pemilik melayani audio sebelum SCTP dan video. Batasnya 64 paket audio, 64 percobaan SCTP dan 64 paket video. Saat soket sibuk, audio yang gagal dilepas. Datagram DTLS yang tertunda mendapat giliran sebelum fragmen baru. Video mengikuti anggaran dan batas usia antreannya.

## Menutup sesi

Satu pemilik menjalankan I/O. Pasang `defer release(move session)` segera setelah `create` berhasil. Pemilik boleh memanggil `close(mut session)` berulang kali. Hasil `Complete` berarti callback sudah kembali, antrean dibuang dan port UDP sudah dilepas. Sesi yang ditutup sebelum `answer` berhasil tidak mengirim pemberitahuan.

* **Dari callback** gunakan `poll_with` untuk meminjam sesi dan panggil `close(mut owner)`. Hasilnya `Deferred`. Kembalilah dari callback agar pemilik dapat menyelesaikan penutupan. Menutup dari `TargetBitrate` awal membatalkan pemberitahuan `Connected`. Setiap sesi yang dimulai berakhir dengan satu `Disconnected(reason)`. Menutup lagi di dalam pemberitahuan ini juga menghasilkan `Deferred`.
* **Dari thread lain** salin `close_handle(session)?` setelah `answer` berhasil. Panggilan `handle.close()` membangunkan pemilik dan menunggu `Complete`. Terus jalankan `poll` atau `poll_with` di pemilik hingga selesai. Jangan menunggu thread penutup dari callback atau memakai handle untuk menunggu di thread pemilik. Callback yang tidak pernah kembali menahan semua penunggu.
* **Saat aktivasi gagal** perbaiki tawaran atau alamat lalu ulangi pada port yang sama jika sesi masih `Bound`, termasuk setelah `AnswerFailed`. Jika persiapan proteksi atau I/O gagal, `answer` mengembalikan `Protection` atau `Io` tanpa SDP. Buat sesi baru.

`phase`, `stats` dan `local_port` kini memerlukan layanan `Rtc` untuk mendeteksi permintaan tutup dari luar. [Uji sesi](scripts/session-test.sh) menyalin paket ke direktori sementara agar simulasi kegagalan hanya berlaku selama pengujian.

## Mengaktifkan transport terlindungi

Kirim SDP melalui signaling yang sudah diautentikasi oleh aplikasi. Jika pihak lain bisa mengganti SDP, ia juga bisa mengganti sidik yang dipakai untuk memeriksa sertifikat. Batasi akses ke SDP mentah dan jangan mencatatnya di log. Setiap `create` menghasilkan identitas sementara baru.

Tawaran `passive` membuat sesi lokal bertindak sebagai klien DTLS. Tawaran `active` atau `actpass` menjadikannya server. Selama `Securing`, terus panggil `poll`. Sesi menerbitkan `Connected` sekali setelah izin ICE aktif, sertifikat cocok, profil `SRTP_AES128_CM_SHA1_80` disepakati dan kedua konteks proteksi terpasang. Saat itu `stats(session)?.dtls_connected` dan `connected` bernilai benar.

| Hasil | Langkah aplikasi |
| --- | --- |
| `InvalidOffer` dari `answer` | Periksa peran dan format sidik SHA-256, yaitu 32 pasangan heksadesimal yang dipisahkan titik dua. Perbaiki tawaran saat sesi masih `Bound`. |
| `Disconnected(IdentityMismatch)` | Periksa identitas di kedua ujung dan asal SDP. Ketiadaan sertifikat atau penolakan awal server sebelum menyerahkan identitas juga bisa menghasilkan alasan ini. |
| `Disconnected(Protection)` | Periksa dukungan DTLS, kesepakatan profil dan keberhasilan pemasangan konteks. |
| `Disconnected(HandshakeTimeout)` | Periksa keterjangkauan peer dan jadwal `poll`. Batas pertukaran DTLS adalah 30 detik sejak `Securing`. |

Setelah `Disconnected`, lepaskan sesi dan buat sesi baru untuk mencoba lagi. [Penyedia native](packages/rtc/native/transport.c) menyimpan kunci di sisi C, menghapus salinan sementara hasil ekspor dan melepas konteks saat sesi ditutup. Jika pengiriman mendeteksi kegagalan proteksi, ambil peristiwa terakhir lewat `poll`.

`sr_attempts` menghitung upaya kirim Sender Report (SR) setelah ada media terkirim, paling sering sekali setiap 500 ms per sumber. `rr_received` menghitung datagram sah yang memuat Receiver Report (RR). Sesi menyimpan riwayat 64 indeks per sumber untuk maksimal 16 sumber per arah. Laporan dari alamat lain, laporan rusak dan salinan yang sudah diterima tidak menambah hitungan.

Untuk memeriksa penyedia secara terpisah setelah `blood test`, jalankan perintah berikut dari akar workspace. [Uji native](packages/rtc/scripts/transport_test.c) memakai vektor publik libSRTP dan menyimulasikan kegagalan pemasangan kunci hanya di program uji.

```sh
mkdir -p .blood
cc -std=c11 -Ipackages/rtc/.rtc-deps/include -Wall -Wextra -Werror packages/rtc/scripts/transport_test.c \
  -Lpackages/rtc/.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test
.blood/transport_test
```

## Mengirim Opus

Periksa `answer(...).negotiated.audio_enabled` sebelum menyiapkan audio. Jika peer menerima `opus/48000/2`, `audio_pt` berisi nomor format RTP. Gunakan `audio_stereo` sebagai petunjuk untuk encoder. Nilainya berasal dari `stereo=1` atau `sprop-stereo=1` pada format yang dipilih dalam tawaran. Video tetap berjalan saat audio tidak tersedia.

Setelah `Connected`, panggil [`send_audio(mut session, opus, timestamp_48khz)`](packages/rtc/media.blood) sekali untuk setiap paket Opus yang sudah dikodekan. Timestamp menandai sampel pertama. Pada jam 48 kHz, dua paket berjarak 20 ms memakai waktu 48.000 dan 48.960, misalnya. Aplikasi boleh memakai ulang buffer setelah fungsi kembali.

| Hasil | Arti bagi aplikasi |
| --- | --- |
| `()` | Antrean sudah menyimpan salinan paket. Terus panggil `poll` agar sesi mengirimnya sebelum video, termasuk saat anggaran video negatif. |
| `InvalidAudio` atau `TooLarge` | Paket kosong atau melebihi 1.200 byte. Sesuaikan keluaran encoder. |
| `NotReady` atau `Disabled` | Tunggu `Connected` atau lewati audio jika negosiasi tidak mengizinkan pengiriman. |
| `QueueFull` | Semua 64 slot terisi. Lewati paket baru dan pertahankan jam sampel. |

Setiap paket mendapat satu kesempatan kirim. Jika soket sibuk, sesi melepas slot dan melanjutkan ke paket berikutnya. `stats(session)?.audio_packets_sent` dan `audio_bytes_sent` hanya menghitung datagram yang diterima soket. Jumlah byte mencakup header RTP dan tag SRTP. Laporan RTCP menghitung oktet Opus saja.

## Menyamakan jam audio dan video

Setelah `answer` berhasil dan sebelum mengirim media pertama, Anda bisa memanggil `set_media_clock(mut session, host_time_ns)?`. Gunakan waktu tangkap monoton dalam nanodetik dari jam yang sama dengan `Rtc.media_now_ns()`. Panggilan berikutnya sebelum pengiriman mengganti acuan kedua media. Di luar tahap ini Anda menerima `WrongState`.

Aplikasi tetap mengisi timestamp paket. Untuk setiap waktu tangkap, ubah detik utuh dan sisa nanodetik menjadi tick pada 90 kHz untuk video atau 48 kHz untuk Opus. Bulatkan ke bawah dan ambil 32 bit terbawah. Pada 1,017 detik, hasilnya 91.530 dan 48.816. Tanpa acuan atau sebelum waktunya tercapai, laporan tiap sumber memakai timestamp kiriman sukses terakhir ditambah waktu monoton yang berlalu.

Jika SDP menyepakati `playout-delay`, setiap paket dalam satu frame membawa batas yang sama. Minimum selalu nol. Maksimum menjadi 350 ms selama dua detik sejak audio terakhir berhasil dikirim. Saat audio kedaluwarsa, batas kembali ke nol untuk satu pembaruan. Sesudahnya, RTT, antrean dan kehilangan menentukan batas berikutnya. Petunjuk ini tidak menjamin waktu tampil di browser.

## Membaca laporan RTCP dan meminta keyframe

Setelah paket RTP pertama berhasil dikirim, sesi mengirim SR untuk sumber itu lalu mengulanginya setiap 500 ms selama aplikasi memanggil `poll`. SR video dan audio yang jatuh tempo bersamaan memakai waktu NTP yang sama. Jam RTP masing-masing maju 90 dan 48 tick per milidetik. Setelah jeda panjang, sesi mengirim satu laporan per sumber yang jatuh tempo.

`stats(session)?.rtt_ms` memakai sampel positif terbaru dari ICE atau RR yang merujuk salah satu dari 64 SR video terakhir yang berhasil dikirim. Blok untuk sumber lain dan selisih waktu yang tidak masuk akal mempertahankan sampel terakhir. Jumlah `rr_received` dapat bertambah meski RTT tetap.

Jika SDP mengizinkan PLI atau FIR, tangani `RequestKeyframe` dengan meminta encoder menghasilkan gambar acuan baru. Aplikasi tetap mengirim gambar lewat `send_video`. Kedua jenis permintaan berbagi jeda 300 ms. Permintaan selama jeda tidak diputar ulang. `pli_count` dan `fir_count` menghitung tiap jenis yang sah sekali per datagram, termasuk yang tertahan oleh jeda. Sesi menyimpan nomor FIR terakhir untuk setiap SSRC peminta yang menargetkan video ini. Pengulangan nomor yang sama dari peminta itu diabaikan, termasuk setelah peminta lain mengirim FIR.

## Mengatur antrean dan laju video

Atur `Config.mtu` sebelum `create`. Nilai 0 memilih 1.200 byte. Nilai 1 sampai 40 menghasilkan `InvalidConfig`. Anggaran muatan video berkurang saat peer menyepakati ekstensi RTP. Sisakan ruang untuk proteksi saat memilih MTU. Dengan MTU 1.200 dan kedua ekstensi, datagram UDP bisa mencapai 1.202 byte untuk video atau 1.204 byte untuk RTX.

`send_video` mengembalikan jumlah paket yang diterima antrean. Jika frame memerlukan lebih dari 2.048 slot, `FrameTooLarge` menandai penurunan target pada putaran I/O berikutnya. Sesuaikan encoder saat menerima `TargetBitrate`. Jika hanya ruang tersisa yang kurang, `QueueFull` menolak seluruh frame tanpa mengubah nomor RTP. Terus jalankan `poll` atau `poll_with` agar pengirim dapat mengosongkan antrean dan mencoba kembali datagram yang tertahan.

Video dan RTX berbagi anggaran kirim. Setelah pembuangan atau penolakan, tangani `RequestKeyframe` saat antrean turun ke 1.024 paket atau kurang. Hambatan soket lebih dari 150 ms dapat memicu pemulihan lebih awal. Satu permintaan pemulihan antrean yang tertahan oleh jeda 300 ms tetap menunggu. `stats(session)?.slab_drops` bertambah satu per frame yang ditolak karena kapasitas dan satu per paket yang dibuang saat pengiriman. `target_bitrate_bps` menunjukkan target encoder saat ini.

## Menyesuaikan bitrate encoder

Saat `answer`, target awal 4 Mbps mengikuti rentang `Config.min_bps` dan `Config.max_bps`. Rentang bawaan 300.000 sampai 25.000.000 bit per detik. Bila maksimum lebih rendah dari minimum, sesi menyamakan keduanya dengan minimum.

Panggil `set_bitrate_limits(mut session, 0, 6000000)?` untuk mempertahankan minimum dan membatasi target ke 6 Mbps. Nol mempertahankan sisi itu dari permintaan terakhir. Pemilik sesi menerapkan pasangan batas saat `answer` atau pada putaran I/O berikutnya. Setelah sesi ditutup, panggilan ini menghasilkan `Closed`.

Tangani `TargetBitrate(bps)` sejak awal. RTT pertama dari pemeriksaan ICE dapat menaikkan target sebelum `Connected`. Jika peer menyepakati ekstensi TWCC dan `transport-cc`, laporan kedatangan video dan RTX membantu pengirim menyesuaikan target serta laju paket. Tanpa laporan, video tetap berjalan. Frame yang terlalu besar dapat menurunkan target hingga batas minimum.

Baca `stats(session)?.target_bitrate_bps` untuk target terbaru. `available_outgoing_bitrate_bps` memakai estimasi yang sama. Perubahan kecil dari TWCC dapat menunggu hingga 200 ms sebelum pemberitahuan berikutnya selama aplikasi terus memanggil `poll`.

## Mengukur sesi desktop di satu Mac

Di macOS arm64, jalankan dua sesi IPv4 dengan jendela uji Host 120 × 80. Izinkan perekaman jendela saat diminta. Simpan keluaran JSON di luar repositori.

```sh
tests/e2e/measure-macos.sh normal > /tmp/rtc-a.json
tests/e2e/measure-macos.sh normal > /tmp/rtc-b.json
tests/e2e/measure-macos.sh compare /tmp/rtc-a.json /tmp/rtc-b.json
```

[Laporan Blood](tests/e2e/measure/README.md) mencocokkan frame memakai sesi dan waktu RTP. Periksa sampel yang tidak berpasangan karena Host masih dapat mengirim setelah Viewer tutup. Bandingkan waktu balasan pesan dengan waktu hingga ScreenCaptureKit melihat pilihan di jendela Viewer. Pengamatan ini tidak mengukur waktu panel fisik.

## Memulihkan paket video dengan RTX

Pada pasangan Blood di macOS, terus panggil `poll_receiver` selama menunggu gambar. [Receiver](docs/specs/0036-pemulihan-paket-nack-dan-rtx.md) menawarkan RTX PT 97 untuk H.264 PT 96. Setelah melihat celah, penerima dapat meminta paket itu satu kali dalam jendela pengurutan. Salinan pertama yang sesuai mengisi celah. Batas tunggu gambar tetap 500 ms. Jawaban profil lama dengan PLI saja tetap dapat dipakai.

Jika peer menawarkan NACK umum dan `rtx/90000` dengan `apt` yang menunjuk PT video terpilih, jawaban SDP memasangkan kedua SSRC melalui `FID`. Terus panggil `poll` atau `poll_with`. Sesi menangani NACK untuk SSRC video asli dan mengirim ulang muatan melalui SRTP. Peer membaca nomor urut asli dari dua byte pertama muatan RTX.

Riwayat memuat hingga 2.048 paket yang berhasil dikirim. Jika entri sudah tertimpa atau umurnya melewati 2.000 ms, aplikasi dapat menerima `RequestKeyframe` dengan jeda yang sama seperti PLI dan FIR. Permintaan berulang yang terlalu cepat dan anggaran yang habis tidak memicu keyframe. Tanpa RTX, PLI dan FIR tetap tersedia jika disepakati.

`stats(session)?.nack_count` menghitung satu datagram kontrol sah meski meminta beberapa paket. `video_packets_sent` dan `video_bytes_sent` sudah mencakup `rtx_packets_sent` dan `rtx_bytes_sent`. Hitungan byte memakai panjang datagram UDP setelah proteksi. Kegagalan UDP saat RTX tidak menambah hitungan sukses. NACK berikutnya dapat meminta paket itu lagi.

## Mengirim H.264

Saat sesi masih `Bound`, aplikasi dapat memanggil `set_preferred_codec(mut session, .H264)?`. H.264 mode 1 sudah menjadi pilihan awal. Sesuaikan encoder dengan `negotiated.video.profile_level_id` yang bertipe `Option<str>` dan bernilai `None` untuk H.265. Setelah `Connected`, kirim satu gambar lengkap lewat [send_video](packages/rtc/video.blood).

```blood
let frame = VideoFrame {
    data: encoded, format: .Avcc, timestamp_90khz: 90000,
    keyframe: true, sps, pps
}
let packets = send_video(mut session, frame)?
```

Pada AVCC setiap NAL diawali panjang empat byte dalam urutan jaringan. Untuk Annex B, gunakan `.AnnexB` dengan awalan tiga atau empat byte. Berikan SPS dan PPS mentah tanpa awalan bila keduanya belum ada dalam keyframe. Pengirim mengabaikan pasangan yang tidak lengkap. Jumlah paket mencakup parameter dan semua fragmen. Aplikasi dapat memakai ulang buffer setelah fungsi kembali. Terus panggil `poll` untuk mengirim antrean.

[Uji penerima](scripts/video-test.sh) memeriksa muatan setelah membuka SRTP. [Uji Chromium](scripts/browser-ipv4.mjs) memutar gambar merah dari Annex B dan gambar biru dari AVCC dengan parameter terpisah dari masukan gambar.

## Mengirim H.265 dan Main10

Sebelum `answer`, panggil `set_preferred_codec(mut session, .H265)?` lalu `set_prefer_h265_main10(mut session, true)?`. Setelah jawaban berhasil, keduanya mengembalikan `WrongState`. Periksa `negotiated.video` sebelum menyiapkan encoder. Profil 2 berarti Main10, profil 1 berarti Main. Profil yang absen tidak menjamin Main10. Sesi dapat memilih H.264 mode 1 atau gagal dengan `NoVideo` jika tidak ada pilihan yang cocok. `stats(session)?.negotiated` menyimpan salinan hasil setelah negosiasi. Karena itu `SessionStats` tidak lagi mendukung `Copy`.

Jika jawaban memilih H.265, kirim gambar setelah sesi terhubung. Untuk `.Hvcc`, awali setiap NAL dengan panjang empat byte dalam urutan jaringan. Format `.AnnexB` juga tersedia. Encoder memasok kedalaman warna yang sesuai.

```blood
let frame = VideoFrame {
    codec: .H265, format: .Hvcc, data: encoded, timestamp_90khz: 90000,
    keyframe: true, vps, sps, pps
}
let packets = send_video(mut session, frame)?
```

Berikan VPS, SPS dan PPS mentah jika belum ada di keyframe. Pengirim menyisipkan set lengkap dalam satu AP bila muat. Jika tidak, setiap parameter dikirim terpisah. Unit besar dipecah menjadi FU. Terus panggil `poll` untuk mengirim antrean.

Uji dekode memakai Python 3.11 dengan PyAV dan libx265 hanya pada penerima uji dan pembuat gambar. Jalankan dari akar paket setelah dependensi RTC siap.

```sh
python3.11 -m venv .blood/hevc
.blood/hevc/bin/python -m pip install av==18.1.1
./scripts/video-test.sh --main10
```

## Membaca statistik sesi

Pemilik I/O mengambil salinan dengan `let snapshot = stats(session)?`. Pekerja memakai `p.stats()?`. Salinan tetap berlaku setelah renegosiasi dan penutupan. Untuk melihat keadaan terakhir, baca statistik di dalam callback `Disconnected` pada `poll_with`. Setelah sesi ditutup, `stats` mengembalikan galat `Closed`. Gunakan `phase(session)` jika hanya perlu mengetahui apakah sesi sudah ditutup.

`frames_queued` bertambah setelah seluruh frame masuk antrean. `keyframes_queued` menghitung bagian yang ditandai `keyframe` oleh aplikasi. Penghitung paket dan byte naik ketika soket menerima datagram. `sr_attempts` mencakup percobaan pengiriman laporan yang gagal. Semua total berhenti di nilai maksimum `u64`. Untuk memastikan media sampai, periksa penerima secara terpisah. [Kamus statistik](docs/specs/0023-statistik-sesi-untuk-aplikasi.md) memuat satuan dan padanan C.

## Memantau persetujuan ICE

[Scope 0004](docs/scope/0004-pemilihan-peer-dan-persetujuan-ice.md) memungkinkan sesi memilih jalur dari permintaan STUN yang sah atau balasan atas pemeriksaan kandidat SDP. Browser memegang peran `controlling`.

[Migrasi alamat peer](docs/specs/0019-migrasi-alamat-peer.md) berjalan lewat ICE tanpa perintah tambahan. Sebelum pertukaran DTLS dimulai, calon yang sudah dinominasikan dan menjawab pemeriksaan balik bisa memulai pertukaran. Selama pertukaran, sesi mempertahankan jalur itu.

Setelah terhubung, sesi terus mengirim ke alamat lama sampai calon baru menjawab pemeriksaan balik yang sesuai. Perpindahan IPv4 ke IPv6 atau sebaliknya mempertahankan nomor RTP dan kanal pesan. Aplikasi tidak menerima `Connected` kedua. Untuk menguji kedua arah melalui relay UDP lokal, jalankan `node scripts/browser-ipv4.mjs --migration --release`.

Gunakan [`stats(session)?`](packages/rtc/session.blood) untuk membaca keadaan saat operasi I/O terakhir. `ice_connected` mencatat bahwa jalur pernah dipilih. Nilainya bisa benar ketika `nominated` masih salah atau sesi sedang ditutup. `confirmed` menunjukkan bahwa tujuan aktif telah menjawab pemeriksaan balik. `rtt_ms` menyimpan sampel terakhir dalam milidetik. Tunggu `Connected` sebelum mengirim video dan periksa `datachannel_open` sebelum membalas pesan.

`consent_until` memakai jam monoton `Rtc.now()`. Batas awalnya 30 detik sejak jalur dipilih. Hanya balasan sukses yang sah dari IP dan port aktif untuk transaksi yang masih berlaku yang memperpanjang izin 30 detik. Penolakan 403 yang sah dari calon menghapus calon itu. Penolakan yang sama dari tujuan aktif menutup sesi dengan `ConsentRevoked`. Saat tenggat tercapai, sesi ditutup dengan `ConsentExpired`.

Terus panggil `poll` agar pemeriksaan dan pemberitahuan berjalan meski tidak ada media. Jika fungsi kirim mendeteksi kedaluwarsa lebih dulu, transport langsung dilepas. Ambil `Disconnected(ConsentExpired)` sekali lewat `poll` atau handler baru pada `poll_with` berikutnya, meski `close` sudah diulang. Observer yang sudah dilepas tidak dipanggil lagi. Jika itu terjadi di dalam callback `poll_with`, callback menerima peristiwa terakhir sebelum `poll_with` selesai.

## Membaca jawaban SDP

`answer` menghasilkan `Answer.sdp` untuk browser dan `Answer.negotiated` untuk aplikasi. Periksa `video.enabled` sebelum mengirim. Video yang dijawab `inactive` membuat `send_video` mengembalikan `Disabled` setelah terhubung. Paket pertama memakai `video.pt` serta ID `playout_delay_ext_id` dan `twcc_ext_id` yang disepakati. Izin umpan balik `fb_transport_cc` terpisah dari ID TWCC.

Jika `answer` gagal saat sesi masih `Bound`, perbaiki tawaran atau IP lokal lalu coba lagi dengan sesi yang sama. `NoVideo` berarti video tidak cocok. `InvalidOffer` mencakup MID ganda dan identitas transport yang bertentangan. [Tes negosiasi](packages/rtc/sdp_tests.blood) mencakup batas masukan dan percobaan ulang.

`audio_enabled`, `audio_pt`, `audio_stereo` dan `video.rtx_pt` menunjukkan hasil negosiasi. Lihat [pengiriman Opus](#mengirim-opus) untuk mengatur encoder dan menangani antrean penuh.

## Urutan kerja

| Tahap | Pertanyaan utama | Hasil yang diharapkan |
| --- | --- | --- |
| 1. [Plan](docs/plan/) | Bagaimana TailRTC bekerja dan bagian mana yang perlu dipelajari lebih dulu? | Peta modul, hubungan antarmodul, dependensi eksternal, risiko, dan urutan pengerjaan. |
| 2. [Scope](docs/scope/) | Dari hasil pemetaan, apa yang akan didukung bloodrtc? | Batas fitur, platform, dan kompatibilitas yang ditargetkan, termasuk hal yang ditunda atau dikecualikan. |
| 3. [Specs](docs/specs/) | Bagaimana kita membuktikan bahwa setiap fitur dalam cakupan berperilaku sesuai harapan? | Kontrak API, masukan dan keluaran, perubahan status, kondisi kesalahan, serta kriteria penerimaan yang bisa diuji. |

Setiap keputusan dalam scope mengacu pada temuan di plan. Setiap spesifikasi mengacu pada fitur dalam scope dan mencantumkan fungsi atau pengujian TailRTC yang menjadi rujukan. Jika perilaku Blood sengaja berbeda, catat perbedaan dan alasannya di spesifikasi.

## Sumber acuan

Folder [tailrtc/](tailrtc/) menyimpan salinan kode C dari commit tersebut. Salinan ini dipertahankan tanpa perubahan agar dokumentasi dan pengujian memiliki acuan yang sama.

| Referensi | Yang bisa ditelusuri |
| --- | --- |
| [README TailRTC](tailrtc/README.md) | Tujuan mesin WebRTC, fitur, dan batasan desain aslinya. |
| [API publik C](tailrtc/include/tailrtc.h) | Konfigurasi, siklus hidup sesi, fungsi publik, dan callback. |
| [Implementasi C](tailrtc/src/) | Alur koneksi, pemrosesan paket, pengiriman media, dan DataChannel. |
| [Pengujian C](tailrtc/tests/) | Contoh masukan, kasus batas, dan perilaku yang diperiksa oleh proyek asal. |
| [Konfigurasi build](tailrtc/CMakeLists.txt) | Berkas yang dikompilasi, dependensi, dan pilihan untuk tiap platform. |

## Prototipe Blood

[rtp_rtcp.blood](packages/rtc/rtp_rtcp.blood) mengadaptasi perhitungan panjang header RTP dan batas jeda pemutaran dari [`src/rtp_rtcp.c` karya Lewis Orton](tailrtc/src/rtp_rtcp.c#L23). Setelah menyiapkan pustaka native, jalankan `blood run bloodrtc.main` untuk mencoba [demo perhitungan](packages/rtc/main.blood) tanpa membuka sesi jaringan. Pengujian C memiliki [petunjuk tersendiri](tailrtc/README.md).

## Lisensi dan atribusi

TailRTC merupakan bagian dari TailRemote karya Lewis Orton dan menggunakan [GNU AGPL-3.0](LICENSE). Lihat juga [pemberitahuan lisensi pihak ketiga](THIRD_PARTY_LICENSES.md) dari repositori asal.
