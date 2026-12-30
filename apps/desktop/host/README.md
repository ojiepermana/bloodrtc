# Host macOS

Program Blood untuk satu sesi IPv4 lokal atau Tailscale. Dari akar workspace, sediakan Blood 0.0.23 dan [alat native RTC](../../../packages/rtc/README.md). Untuk uji browser siapkan juga Node, npm dan uv.

```sh
./scripts/prepare-rtc.sh
blood build rtchost.main -o ./rtchost
./rtchost
```

## Panel mandiri

Host dan Viewer menggunakan paket `ui` dari Blood 0.0.23. [Tampilan](panel_view.blood) dan [alur sesi](panel.blood) menggunakan Blood. Untuk port Linux, sediakan implementasi `PanelHost` untuk preferensi, direktori signaling privat dan daftar jaringan. [Implementasi macOS](native/panel.m) memakai Foundation. Sesuaikan juga judul perangkat, ikon sistem, konfigurasi build dan backend tangkapan video untuk platform tujuan.

Tanpa argumen, Host membuka panel **Share This Mac**. Host dapat menunggu tanpa Viewer atau izin perekaman layar. Tombol merah atau **⌘W** menyembunyikan panel ke menu bar macOS. Host dan sesi yang sudah disetujui tetap berjalan. Klik ikon di menu bar untuk melihat status, memilih **Show Host**, mengaktifkan atau mematikan Remote, menyalin tautan per jaringan, atau keluar lewat **Quit BloodRTC Host**. Saat ada permintaan, gunakan **Review Request…** atau **Deny Request**. Saat berbagi layar, **Stop Sharing** mengakhiri sesi tanpa mematikan Remote. Klik ikon Dock untuk langsung membuka panel. Permintaan akses baru menampilkan panel untuk persetujuan. Gunakan **Remote Off** untuk memutus akses atau **⌘Q** untuk keluar dari Host. Setelah persetujuan lokal, [sesi browser](remote.blood) berjalan di proses Host. [ScreenCaptureKit](native/remote.m) menangkap seluruh layar utama termasuk kursor. VideoToolbox mengirim H.264 hingga 1920 × 1080 dan 120 fps dengan rasio layar dipertahankan. Monitor lain tidak digabung.

Sakelar **Remote** di kanan atas mengatur akses melalui panel ini. Saat pertama dibuka, akses aktif. **Off** memutus sesi aktif, menghentikan penantian dan menonaktifkan salinan tautan. Host mengingat pilihan terakhir saat dibuka kembali. Aktifkan lagi untuk membuat direktori baru dan salin ulang tautan browser. Sakelar ini hanya mengatur sesi milik panel, termasuk koneksi lewat tautan yang disalin. Proses uji yang dijalankan terpisah dari panel tetap independen.

Untuk membuka Host lewat Finder, jalankan `./scripts/build-host-macos.sh` lalu `open ".blood/BloodRTC Host.app"`. Untuk pengujian Viewer lokal lewat terminal, lihat bagian [Jendela desktop](#jendela-desktop). Untuk membangun Host saja, gunakan perintah `blood build` di atas.

## Stream Settings

Kartu **Stream Settings** selalu terlihat di halaman utama Host, tepat di bawah kartu koneksi atau sesi. Host menyimpan satu [profil](settings.blood) di preferensi macOS. Saat kanal WebRTC dibuka, browser menerima profil itu. Perubahan satu opsi di Host atau di **Settings** pada browser dengan **Allow control** berlaku langsung dan menjadi bawaan untuk sesi berikutnya. Jika kedua pihak mengubah opsi yang sama, nilai terakhir yang diterima Host berlaku.

| Opsi | Pilihan | Bawaan |
| --- | --- | --- |
| System audio | Off / On, hanya dari Host sebelum sesi | Off |
| Volume viewer | Slider 0–100%, langkah 1% | 75% |
| Frame rate | Slider 30–120 fps, langkah 1 fps | 30 fps |
| Video | Target 5, 10, 20, 30, 50 atau 100 Mbps | 5 Mbps |
| Scrolling | Standard atau Reverse | Standard |

**System audio** membagikan suara aplikasi Mac melalui Opus mono 48 kHz. Mikrofon tidak digunakan. Periksa pilihan ini sebelum menyetujui koneksi. Untuk menghentikan transmisi suara, hentikan sesi dan matikan **System audio** sebelum menyambung lagi. Sakelar **Audio playback** hanya mengatur pemutaran di browser. Volume sistem Mac tidak berubah. Jika browser memblokir pemutaran, klik **Play sound**.

FPS adalah batas maksimum dan bitrate adalah target. Hasil aktual mengikuti laju penyegaran layar, perubahan gambar, kinerja encoder, dan kapasitas jaringan. Di browser, lepaskan slider untuk menyimpan nilainya di Host.

Dalam mode **View only**, perubahan volume bersifat lokal dan tidak tersimpan di Host. Opsi lain hanya bisa dibaca. Pengaturan ini berlaku untuk viewer browser. Viewer native untuk uji jendela tetap terpisah.

## Browser melalui Wi-Fi, Ethernet atau Tailscale

1. Aktifkan **Remote**. Daftar **Browser links** menampilkan alamat IPv4 privat Wi-Fi dan Ethernet yang aktif, lalu Tailscale bila tersedia. Gulir daftar bila perlu.
2. Klik ikon salin di kanan alamat tujuan. Tanda centang muncul pada baris yang disalin. Host membuka TCP 7445 hanya pada alamat yang dipilih. Salin beberapa baris untuk menyediakan beberapa pilihan koneksi. Setiap alamat memiliki token sendiri.
3. Buka URL lengkap di Chrome atau Chromium pada perangkat tepercaya. Klik **Request access**. Permintaan pertama membatalkan semua tautan untuk sesi itu.
4. Periksa IP peminta di Mac dalam 45 detik. Pilih **Allow control** untuk berbagi layar, mouse dan keyboard, **View only** untuk layar saja atau **Deny** untuk menolak.
5. Saat diminta macOS, buka **System Settings → Privacy & Security**. Aktifkan **Screen & System Audio Recording** untuk BloodRTC Host dan **Accessibility** bila ingin memberi kontrol. Tanpa izin perekaman, sesi dibatalkan. Tanpa izin kontrol, sesi hanya menampilkan layar. Bila macOS meminta, buka ulang Host dan salin tautan baru.
6. Klik video untuk mengetik. Browser mendukung klik kiri, kanan, tengah, klik ganda, seret, gulir dan **Full screen**. [Pemetaan tombol](native/remote_input.m) mengikuti posisi fisik dan tata letak keyboard Mac. Browser atau OS dapat menahan pintasan tertentu. Tombol dilepas ketika fokus hilang.
7. Pilih **Stop sharing** di Host atau **Disconnect** di browser untuk mengakhiri sesi. **Remote Off** juga menutup akses. Saat layar dikunci atau koneksi hilang, sesi berakhir. Salin ulang tautan untuk sesi berikutnya.

**Jaringan lokal.** Gunakan hanya pada jaringan tepercaya. Halaman dan pertukaran SDP memakai HTTP tanpa TLS. Host menerima permintaan dari subnet yang sama pada alamat privat 10.0.0.0/8, 172.16.0.0/12 atau 192.168.0.0/16. Antarmuka virtual dan loopback tidak ditampilkan.

**Tailscale.** Hubungkan kedua perangkat ke tailnet. Panel memeriksa `status --json --peers=false` melalui CLI di `/Applications/Tailscale.app` dan mencocokkan alamat dengan antarmuka utun. Jalur ini memakai `tailscale_only`. Host tidak mengubah kebijakan jaringan, Serve atau Funnel. Pastikan perangkat tujuan dapat menjangkau TCP 7445 dan UDP WebRTC pada port dinamis Host.

Setelah penyiapan browser di bawah, gunakan `node tests/e2e/tailnet.mjs --lan` untuk LAN dan `node tests/e2e/tailnet.mjs` untuk Tailscale. Pastikan port 7445 kosong saat pengujian. Keduanya memakai Chromium pada satu Mac dan salinan workspace sementara. Gambar dan nada sintetis melewati encoder H.264 dan Opus melalui WebRTC. Tes memeriksa pembaruan profil dan pemuatan ulang di proses Host berikutnya. Pencatat event menggantikan pengiriman input sistem. Tes memeriksa token salah, pemakaian ulang token, mode kontrol dan mode lihat saja.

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
