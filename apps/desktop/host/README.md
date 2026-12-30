# Host macOS

Program Blood untuk satu sesi IPv4 loopback. Dari akar workspace, sediakan Blood 0.0.23 dan [alat native RTC](../../../packages/rtc/README.md). Untuk uji browser siapkan juga Node, npm dan uv.

```sh
./scripts/prepare-rtc.sh
blood build rtchost.main -o ./rtchost
./rtchost
```

## Panel mandiri

Host dan Viewer menggunakan paket `ui` dari Blood 0.0.23. [Tampilan](panel_view.blood), [ilustrasi](monitor.blood) dan [alur sesi](panel.blood) menggunakan Blood. Untuk port Linux, sediakan implementasi `PanelHost` untuk nama perangkat, preferensi, direktori signaling privat dan proses anak. [Implementasi macOS](native/panel.m) memakai Foundation. Sesuaikan juga judul perangkat, ikon sistem, konfigurasi build dan backend tangkapan video untuk platform tujuan.

Tanpa argumen, Host membuka panel **Share This Mac**. Panel tetap aktif sampai ditutup, tanpa Viewer atau izin perekaman layar saat menunggu. Status **Ready** berarti Host menunggu tawaran lokal dalam direktori privat. Tidak ada layanan LAN, akses browser atau tangkapan layar penuh.

Sakelar **Remote** di kanan atas mengatur akses melalui panel ini. Saat pertama dibuka, akses aktif. **Off** memutus sesi aktif, menghentikan penantian dan menonaktifkan kedua tombol. Host mengingat pilihan terakhir saat dibuka kembali. Aktifkan lagi untuk membuat direktori baru dan salin ulang perintah Viewer. Sakelar ini hanya mengatur sesi milik panel, termasuk koneksi lewat perintah yang disalin. Proses uji yang dijalankan terpisah dengan `--desktop` tetap independen.

Untuk mencoba koneksi, jalankan `blood build rtcviewer.main -o ./rtcviewer` di terminal lain. Letakkan `rtcviewer` di sebelah `rtchost`. Klik **Open Viewer** atau gunakan **Copy Viewer Command** untuk menjalankan perintah di Terminal pada Mac yang sama. Pilih 17 atau 42 dalam 30 detik sejak sesi dimulai. Hanya jendela uji yang ditangkap. Setelah sesi berakhir, Host menghapus direktori sesi dan menyiapkan direktori baru. Salin ulang perintah untuk sesi berikutnya.

Untuk membuka Host lewat Finder, jalankan `./scripts/build-host-macos.sh` lalu `open ".blood/BloodRTC Host.app"`. Build lokal ini menyertakan Viewer untuk tombol **Open Viewer**. Viewer hanya dijalankan saat diminta. Untuk membangun Host saja, gunakan perintah `blood build` di atas.

## Uji browser

```sh
./scripts/prepare-rtc.sh --browser
node scripts/browser-ipv4.mjs --host
```

Driver uji menjalankan Host dengan `--browser` dan mengirim satu baris JSON berisi alamat, tawaran SDP dan dua gambar acuan melalui pipa. Host menjawab SDP melalui pipa yang sama. Chromium menerima H.264 merah dan biru lewat WebRTC dan menguji format pesan v1 dengan mengirim `ping:17` pada kanal `input` dan menunggu `pong:17`. Driver menguji port setelah penutupan dan mengirim konfirmasi sebelum Host keluar. Tidak ada tangkapan desktop atau aksi input sistem.

[AGPL-3.0](LICENSE). Host memakai API bloodrtc 0.1.0 dan [penyedia native RTC](../../../packages/rtc/README.md#lisensi).

## Satu pilihan dari Viewer

Jalankan `./tests/e2e/input-macos.sh` dari akar workspace setelah penyiapan native. Mode `./rtchost --input DIREKTORI` menunggu tawaran [Viewer](../viewer/README.md) dalam direktori kosong privat yang sama selama paling lama sepuluh detik. Host mengembalikan tawaran yang diterima beserta jawaban SDP. Host hanya menerima satu kanal bernama `input`. Setelah menerima tiga byte `[1, 1, n]` dengan `n` dari 1 sampai 255, Host menerapkan pilihan lokal dan membalas `[1, 2, n]` lewat RTC. Nomor 17 dan 42 menjadi contoh format aplikasi v1.

Saat terhubung, Host mengirim SPS, PPS dan gambar IDR merah 64 × 64. Ketika pilihan masuk, Host mengirim gambar P yang mengacu pada IDR itu. Nomor ganjil menghasilkan biru dan nomor genap menghasilkan hijau. Contoh memakai `mtu: 60` agar ketiga bentuk paket H.264 muncul dalam satu sesi. Semua gambar acuan tertanam di program.

## Video bernomor

Mode `--video DIREKTORI` memakai satu kanal input v1 dan satu koneksi IPv4 loopback. Dalam 30 detik Host menunggu tawaran, mengirim gambar 00 saat terhubung lalu menerima satu pilihan 17 atau 42. Host menentukan gambar dari isi pesan kanal. Kedua gambar balasan memakai warna yang sama. Perubahan digit berasal dari gambar yang dikirim lewat H.264.

[Contoh tertanam](reference.blood) berisi tiga gambar IDR Baseline dengan SPS dan PPS. Angka putih memakai kisi 12 × 8. Gambar biru 96 × 64 memakai sel 8 piksel. Gambar hijau 120 × 80 memakai sel 10 piksel. Acuan dikodekan sebelumnya dengan x264, profil Baseline, level 3.1, YUV 4:2:0 dan QP 15. Setiap gambar berdiri sendiri. Waktu RTP untuk kedua pilihan sama.

[Cara mencoba dengan Viewer](../viewer/README.md#video-bernomor). Skrip `./tests/e2e/viewer-macos.sh` juga memakai argumen ketiga khusus uji. `late` menunda konfirmasi sambil tetap melakukan poll. `wrong-ack` mengubah nomor konfirmasi, `wrong-picture` menukar gambar, `invalid` mengirim irisan IDR rusak dan `missing` melewatkan gambar balasan. `invalid-late` mengirim irisan rusak lalu menunda konfirmasi selama 400 ms.

## Jendela desktop

API ScreenCaptureKit untuk mencari jendela proses sendiri memerlukan macOS 14.4 atau lebih baru dan SDK yang menyediakan API tersebut. Pengujian memakai macOS 27.3.1 arm64.

Pada macOS arm64 dengan sesi grafis aktif, jalankan `--desktop DIREKTORI` bersama [Viewer](../viewer/README.md#jendela-desktop). Host membuka jendela uji AppKit berisi angka 00 dan penanda yang berpindah setiap 200 ms. ScreenCaptureKit mencari jendela proses sendiri dengan PID dan ID jendela yang sama. Filter membatasi tangkapan ke jendela itu, tanpa kursor, bayangan atau jendela anak. Jika izin tangkapan ditolak atau jendela hilang, Host menghentikan sesi. Host tidak meminta perubahan izin sistem.

VideoToolbox mengodekan gambar 120 × 80 dengan laju maksimum sepuluh gambar per detik. Encoder memproses satu gambar sekaligus. Adapter menyalin SPS, PPS dan satu IDR ke satu slot yang diganti saat gambar baru selesai. Blood meneruskan gambar lewat RTC dengan waktu RTP yang terus meningkat. Pesan `input` v1 untuk 17 atau 42 mengubah angka di jendela dan memicu konfirmasi lewat kanal yang sama. Host menghentikan sesi satu detik kemudian atau saat mencapai batas 30 detik.

Skrip [uji desktop](../../../tests/e2e/desktop-macos.sh) mengatur `RTC_DESKTOP_TEST` khusus pada Host. `deny` menyimulasikan penolakan saat mencari jendela. `close` menutup jendela saat pilihan masuk. `late-picture` menunda perubahan angka 400 ms agar Viewer menerima 00 sesudah klik. `wrong-picture` menukar angka di jendela dan `wrong-ack` mengubah nomor pada tanda terima. `stop-error` menyimulasikan galat pada callback penghentian setelah Viewer menampilkan pilihan. Host tetap melepas keluaran, encoder dan jendela lalu melaporkan kegagalan.

## Build mandiri pada macOS arm64

Gunakan Blood 0.0.23 dan Command Line Tools. Ambil revisi Git bloodrtc 0.1.0 yang menyertakan header, pustaka statis dan lisensi untuk Mac ini. Ikuti petunjuk penyiapan di README paket RTC. Di package.blood, ganti hanya deklarasi dependensi bloodrtc. Isi url dengan jalur absolut repo Git dan rev dengan SHA lengkap yang sama untuk kedua aplikasi.

```blood
Dep { name: "bloodrtc", source: .Git { url: "/lokasi/rtc", rev: "SHA" }, caps: [.Stdio], allow_ffi: true }
```

Jika paket berada di subdirektori, tambahkan `path: "packages/rtc"` di dalam `.Git`. Dari akar aplikasi jalankan perintah berikut dan simpan package.lock bersama manifes.

```sh
blood pkg lock
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
blood build rtchost.main --frozen -o /tmp/rtchost
```

Pada satu Mac, gunakan direktori privat kosong yang sama untuk `/tmp/rtchost --desktop DIR` dan `/tmp/rtcviewer --desktop DIR 17`. Izinkan perekaman layar untuk Host. Hapus direktori seusai sesi. Signaling desktop v1 memakai offer SDP, salinannya dalam request dan answer SDP. Pesan pilihan v1 di kanal input memakai [1, 1, 17] dan balasan [1, 2, 17]. Versi ini terpisah dari versi pustaka RTC dan mode pengukuran. Jika versi tidak cocok, kembalikan manifes serta lock pasangan yang lulus dan ulangi build.
