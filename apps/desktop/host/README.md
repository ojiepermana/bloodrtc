# Streamly Host untuk macOS

Program Blood untuk satu sesi IPv4 lokal atau Tailscale. Dari akar workspace, sediakan Blood 0.0.23 dan [alat native RTC](../../../packages/rtc/README.md). Untuk uji browser siapkan juga Node, npm dan uv.

```sh
./scripts/prepare-rtc.sh
blood build streamlyhost.main -o ./streamlyhost
./streamlyhost
```

## Panel mandiri

Host dan Viewer menggunakan paket `ui` dari Blood 0.0.23. [Tampilan](panel_view.blood) dan [alur sesi](panel.blood) menggunakan Blood. Untuk port Linux, sediakan implementasi `PanelHost` untuk preferensi, direktori signaling privat dan daftar jaringan. [Implementasi macOS](native/panel.m) memakai Foundation. Sesuaikan juga judul perangkat, ikon sistem, konfigurasi build dan backend tangkapan video untuk platform tujuan.

Tanpa argumen, Host membuka panel **Share This Mac**. Host dapat menunggu tanpa Viewer atau izin perekaman layar. Tombol merah atau **⌘W** menyembunyikan panel ke menu bar macOS. Host dan sesi yang sudah disetujui tetap berjalan. [Ikon menu bar](../../icons/HostTray.png) memakai bentuk gelombang aplikasi Host. Titik menandakan permintaan masuk, kotak menandakan berbagi layar, dan ikon redup berarti Remote mati atau Host offline. Klik ikon di menu bar untuk melihat status, memilih **Show Host**, mengaktifkan atau mematikan Remote, menyalin tautan per jaringan, atau keluar lewat **Quit Streamly Host**. Saat ada permintaan, gunakan **Review Request…** atau **Deny Request**. Saat berbagi layar, **Stop Sharing** mengakhiri sesi tanpa mematikan Remote. Klik ikon Dock untuk langsung membuka panel. Permintaan akses baru menampilkan panel untuk persetujuan. Gunakan **Remote Off** untuk memutus akses atau **⌘Q** untuk keluar dari Host. Setelah persetujuan lokal, [sesi browser](remote.blood) berjalan di proses Host. [ScreenCaptureKit](native/remote.m) menangkap satu layar pilihan termasuk kursor. VideoToolbox mengirim H.264 hingga 3840 × 2160 (atau orientasi potret) dan hingga 120 fps dengan rasio layar dipertahankan. Monitor lain tidak digabung.

Sakelar **Remote** di kanan atas mengatur akses melalui panel ini. Saat pertama dibuka, akses aktif. **Off** memutus sesi aktif, menghentikan penantian dan menonaktifkan salinan tautan. Host mengingat pilihan terakhir saat dibuka kembali. Aktifkan lagi untuk membuat direktori baru dan salin ulang tautan browser. Sakelar ini hanya mengatur sesi milik panel, termasuk koneksi lewat tautan yang disalin. Proses uji yang dijalankan terpisah dari panel tetap independen.

Untuk membuka Host lewat Finder, jalankan `./scripts/build-host-macos.sh` lalu `open ".blood/Streamly Host.app"`. Untuk pengujian Viewer lokal lewat terminal, lihat bagian [Jendela desktop](#jendela-desktop). Untuk membangun Host saja, gunakan perintah `blood build` di atas.

### Satu Host per Mac

Satu Mac dapat menjalankan satu Host dan satu Viewer bersamaan. Batas ini tetap berlaku saat aplikasi dibuka dari folder berbeda, termasuk `.blood`, atau saat binary development dijalankan langsung. Membuka Host lagi di akun yang sama menampilkan panel yang sudah berjalan, termasuk ketika panel disembunyikan di menu bar. Sesi berbagi tetap berjalan.

`./scripts/build-host-macos.sh` otomatis memulai ulang Host yang sedang berjalan setelah [build development](../../../README.md#build-development-macos) berhasil, termasuk saat panel disembunyikan di menu bar. Sebelum keluar, Host memberi tahu Viewer yang memiliki izin otomatis melalui kanal RTC aktif. Viewer tetap berjalan dan menyambung lagi ke Host yang sama. Jika Host sudah ditutup dengan **⌘Q**, skrip membiarkannya tertutup.

## Sleep, login dan Wake on LAN

Buka **Settings** pada panel Host saat tidak ada sesi atau permintaan. Pengaturan di **Availability** bersifat opsional.

| Pengaturan | Dampak |
| --- | --- |
| **Keep awake while Remote is on** | Mencegah Mac tidur otomatis karena tidak aktif selama Host berjalan dan Remote aktif. Layar tetap dapat padam. Remote Off atau keluar dari Host mengakhiri pencegahan tidur. |
| **Open Host at login** | Membuka kembali aplikasi saat akun ini masuk ke macOS. Host mengingat pilihan Remote terakhir. Jika muncul **Approve…**, izinkan di **System Settings → General → Login Items & Extensions**. |
| **Wake on LAN** | Menampilkan pengaturan macOS **Wake for network access**. **Mixed…** berarti sumber daya memakai pengaturan berbeda. Setelah konfirmasi dan persetujuan administrator, perubahan berlaku untuk semua sumber daya termasuk baterai dan tetap berlaku setelah Host ditutup. |
| **Show LAN status after logout** | Meminta persetujuan administrator untuk menjalankan layanan status pada TCP 7445 saat tidak ada pengguna yang masuk. Viewer di subnet LAN yang sama akan melihat **Perlu login**. Pilih **Cancel request** untuk membatalkan persetujuan yang masih menunggu. |

Saat Mac benar-benar tidur, Host tidak dapat memproses permintaan. Dukungan [bangun lewat jaringan](https://support.apple.com/guide/mac-help/mh27905/mac) bergantung pada Mac, sumber daya dan jaringan. Setelah sesi LAN dengan izin **Auto-connect** tersambung, Host mengirim alamat MAC adaptor sesi melalui kanal WebRTC ke Viewer. Viewer menyimpannya untuk [tombol Wake on LAN](../viewer/README.md#wake-on-lan). Saat Mac bangun atau akun kembali aktif, Host menyiapkan koneksi baru jika Remote aktif. Setelah Anda membuka kunci, Viewer memulihkan sesi **Auto-connect** yang tabnya masih terbuka. Untuk sesi **Ask each time**, sambungkan lagi secara manual. Salin ulang tautan browser.

Saat layar terkunci, Mac tidur atau sesi pengguna berakhir, berbagi layar dan kontrol dihentikan. Layanan [status saat logout](native/standby.m) hanya menjawab pemeriksaan status LAN. Layanan ini berjalan sebagai `nobody`, tidak menyediakan desktop di jendela login, tidak memproses permintaan sesi dan tidak membaca kunci Viewer. **Remote Off** juga meminta macOS membatalkan pendaftaran layanan. Jika macOS menolak, nonaktifkan layanan di Login Items. Layanan ini terpisah dari **Open Host at login**.

Untuk layanan saat logout, pasang rilis Host bertanda tangan dan dinotarisasi di `/Applications`, lalu aktifkan opsi tersebut dan izinkan di Login Items. macOS dapat menolak build lokal bertanda tangan ad hoc. Setelah memperbarui aplikasi, matikan lalu nyalakan kembali layanan agar macOS mendaftarkan versi baru. Lihat [Service Management Apple](https://developer.apple.com/documentation/servicemanagement/smappservice).

## Virtual Retina dan mode headless

Saat ada permintaan, klik **Main display · Switch to Virtual Retina** sebelum memilih **View only** atau **Allow control**. Klik lagi untuk kembali ke layar utama. Pilihan berlaku untuk satu sesi kecuali jika Anda mengaktifkan akses otomatis untuk Viewer tersebut. Pada mode utama, Host memakai piksel asli hingga batas 4K tanpa memperbesar sumber kecil atau mengubah resolusi monitor.

**Virtual Retina** membuat layar tambahan 2× untuk sesi macOS yang sudah masuk, termasuk Mac tanpa monitor fisik. Setujui koneksi pertama dari konsol Mac sebelum menggunakannya tanpa monitor. Jika ada monitor, pindahkan jendela aplikasi ke layar **Streamly Retina**. Ini desktop tambahan dalam akun yang sama. Mouse dan keyboard tetap mengontrol Mac secara keseluruhan. Host melepas layar virtual saat sesi berakhir.

Layar dimulai pada 1440 × 900 poin. Dengan [Match Screen](../viewer/README.md#match-screen), aplikasi Streamly mengirim ukuran area video dalam mode jendela dan ukuran layar logis Mac Viewer saat layar penuh. Browser tetap mengirim ukuran area video. Perubahan dikirim setelah 400 ms tanpa perubahan ukuran. Host menyesuaikan paling sering sekali per detik. Area 1280 × 720 menghasilkan video 2560 × 1440. Host membatasi sisi panjang hingga 3840 piksel dan jumlah piksel hingga 3840 × 2160 agar layar Retina yang lebih tinggi tetap bisa mengikuti rasio aslinya. Batas bawah Host adalah 640 × 480 poin. Layar virtual berjalan pada 60 Hz. Profil lama mempertahankan bitrate tersimpan. Untuk teks tajam, coba 20–30 Mbps jika jaringan mencukupi.

Fitur ini memakai API privat CoreGraphics dan bisa gagal pada versi macOS tertentu. Jika layar virtual tidak tersedia, Host mengakhiri sesi tanpa membagikan monitor utama. Untuk menguji perubahan ukuran dengan gambar sintetis, jalankan `node tests/e2e/tailnet.mjs --lan --retina` di Mac dengan LAN aktif. Uji memakai port 17445.

## Akses otomatis untuk Viewer tepercaya

1. Aktifkan **Remote**. Di Streamly macOS, hubungkan lewat IP LAN atau Tailscale. Viewer membuat identitas P-256 di Keychain saat pertama dibuka dan menggunakannya kembali.
2. Bandingkan seluruh 16 karakter **Fingerprint Viewer** dengan kode pada tombol **Trust** di Host. Pilih **Main display** atau **Virtual Retina**. Mengganti layar menghapus centang persetujuan otomatis.
3. Untuk mengizinkan koneksi berikutnya tanpa persetujuan ulang, pilih **Trust … for auto-connect** sampai muncul tanda centang. Pastikan pilihan layar dan **System audio** sesuai. Pilih **View only** atau **Allow control**. Kontrol mengizinkan penggunaan mouse dan keyboard di seluruh Mac.
4. Setelah kanal WebRTC tersambung, Host mencatat kunci publik Viewer yang terverifikasi dan izin yang diberikan. Tanpa centang, **Ask each time** tetap meminta persetujuan setiap kali. Dengan centang, **Auto-connect** berlaku melalui Koneksi Cepat, riwayat dan perangkat tersimpan. Host mengembalikan jenis layar dan kontrol yang sama. Audio memerlukan izin tersimpan dan **System audio** aktif. Clipboard tetap memerlukan persetujuan per sesi.

Di **Settings → Viewer fingerprints**, periksa izin per perangkat. Pilih **Forget** untuk menghapus satu catatan beserta akses otomatisnya atau **Forget all** untuk menghapus semuanya. Untuk mengubah izin, hapus catatan lalu setujui koneksi baru. **Stop sharing** mengakhiri sesi saat ini. **Disconnect and forget all Viewers** mengakhiri sesi sekaligus menghapus seluruh catatan.

Saat jaringan pulih, Mac bangun atau aplikasi dimulai ulang oleh skrip build, Viewer mencoba IP terakhir. Jika IP LAN berubah, Viewer mencari layanan Bonjour `_streamly._tcp` berdasarkan fingerprint Host. Selama Remote aktif di LAN, Host mengumumkan layanan tersebut dan membuktikan identitasnya dengan kunci P-256. Kunci privat disimpan di `~/Library/Application Support/Streamly Host/identity.p256` dengan akses khusus pemilik. Jangan membagikan atau menyalin kunci ini ke Mac lain.

Host meminta Viewer menunggu jika desktop terkunci, akun tidak aktif atau Host masih melayani sesi lain. Setelah desktop siap, Host memeriksa tanda tangan baru dan izin **Auto-connect** yang masih tersimpan sebelum menerima permintaan `/viewer/resume`. Jika izin sudah dicabut atau identitas berubah, Host menolak permintaan otomatis tanpa membuka panel persetujuan.

Jika Anda mengakhiri sesi aktif dengan **Stop sharing**, **Remote Off** atau keluar dari Host, sambungkan lagi secara manual dari Viewer. Izin yang tersimpan tetap berlaku sampai Anda menghapusnya dengan **Forget**.

Host memverifikasi tanda tangan baru atas alamat tujuan, tantangan Host dan penawaran SDP. Pencocokan memakai seluruh kunci publik. Fingerprint pendek ditampilkan untuk pemeriksaan pengguna. Kunci berubah, tanda tangan tidak valid, browser dan tautan sekali pakai selalu memerlukan persetujuan. Izin Virtual Retina dari versi sebelumnya tetap berlaku hanya untuk Virtual Retina. Jika layar virtual gagal dibuat, sesi berhenti. Host tidak beralih ke monitor utama. Signaling memakai HTTP tanpa TLS. Gunakan Tailscale atau LAN yang Anda percaya.

## Clipboard dua arah

Saat Viewer native meminta sinkronisasi, pilih **Sync text, images, files and folders ⇄** untuk berbagi teks, gambar, file dan folder, atau **Deny** pada panel Host. Izin berlaku hanya untuk sesi kontrol saat ini, termasuk untuk Viewer tepercaya. Saat mengirim atau menerima file dan folder, panel menampilkan persentase. Pilih **Cancel** untuk membatalkan transfer itu saja atau **Stop clipboard sync** untuk mematikan sinkronisasi tanpa memutus koneksi.

Setelah diizinkan, setiap salinan baru dari aplikasi apa pun di kedua Mac dapat mengganti clipboard Mac lain. Batasnya 64 KiB untuk teks dan 16 MiB untuk gambar dari editor. Dengan kedua aplikasi terbaru, file dan folder di Finder dikirim bertahap tanpa batas 16 MiB. Periksa ruang disk di tujuan serta isi folder, termasuk file tersembunyi, sebelum menyalin. Versi lama yang hanya mendukung teks tetap menampilkan **Sync text clipboard both ways**. Hentikan sinkronisasi sebelum menyalin informasi pribadi. Lihat [petunjuk Viewer](../viewer/README.md#clipboard-dua-arah).

## Drag and drop dua arah

Dalam sesi kontrol aktif, Viewer bisa menyeret file atau folder langsung ke Finder yang terlihat di video. Host menggunakan izin **Accessibility** untuk mengenali folder di bawah kursor. Untuk arah sebaliknya, pilih satu atau beberapa file dan folder di Finder remote, seret salah satunya keluar dari area video lalu lepas di Finder lokal. Host meminta satu persetujuan untuk seluruh pilihan dan menampilkan jumlah item jika lebih dari satu. Sinkronisasi clipboard boleh tetap mati.

Periksa nama tujuan atau item yang akan dikirim di panel Host sebelum memilih **Accept** atau **Decline**. Klik **Cancel** untuk membatalkan transfer atau **Show in Finder** untuk melihat hasilnya. Aplikasi tidak mengalihkan tujuan Finder yang gagal dikenali ke Downloads.

Untuk mengirim dari Mac Host melalui kartu sesi, seret file atau folder ke kartu **Streamly Host**. Kiriman melalui kartu sesi masuk ke `~/Downloads/Streamly/` setelah Viewer menyetujui. Lihat [petunjuk drag and drop](../viewer/README.md#drag-and-drop-dua-arah).

## Stream Settings

Kartu **Stream Settings** berada di halaman utama Host, tepat di bawah kartu koneksi atau sesi. Host menyimpan satu [profil](settings.blood) di preferensi macOS. Saat kanal WebRTC dibuka, browser menerima profil itu. Perubahan satu opsi di Host atau di **Settings** pada browser dengan **Allow control** berlaku langsung dan menjadi bawaan untuk sesi berikutnya. Jika kedua pihak mengubah opsi yang sama, nilai terakhir yang diterima Host berlaku.

| Opsi | Pilihan | Bawaan |
| --- | --- | --- |
| System audio | Off / On, hanya dari Host sebelum sesi | Off |
| Volume viewer | Slider 0–100%, langkah 1% | 75% |
| Frame rate | Slider 30–120 fps, langkah 1 fps | 30 fps |
| Video | Batas target 5, 10, 20, 30, 50 atau 100 Mbps | 20 Mbps |
| Scrolling | Standard atau Reverse | Standard |

**System audio** membagikan suara aplikasi Mac melalui Opus mono 48 kHz. Mikrofon tidak digunakan. Periksa pilihan ini sebelum menyetujui koneksi. Untuk menghentikan transmisi suara, hentikan sesi dan matikan **System audio** sebelum menyambung lagi. Sakelar **Audio playback** hanya mengatur pemutaran di browser. Volume sistem Mac tidak berubah. Jika browser memblokir pemutaran, klik **Play sound**.

**Video bitrate** membatasi target encoder. Saat berbagi layar, **Target** menunjukkan bitrate yang diterapkan ke encoder dan **Sent** menunjukkan rata-rata video terkirim selama sekitar satu detik, termasuk pengiriman ulang. Keduanya dalam Mbps. Layar diam bisa menghasilkan angka kirim yang jauh lebih rendah.

Host [menyesuaikan bitrate](../../../docs/scope/0040-bitrate-adaptif-host-macos.md) mengikuti laporan kedatangan paket (TWCC) atau kehilangan paket dari Viewer macOS (RTCP RR). Tanpa laporan baru, target tidak berubah otomatis. Penyesuaian ini tidak menimpa profil tersimpan. FPS tetap merupakan batas maksimum. Di browser, lepaskan slider untuk menyimpan pilihan di Host.

Dalam mode **View only**, perubahan volume bersifat lokal dan tidak tersimpan di Host. Opsi lain hanya bisa dibaca. Pengaturan ini juga berlaku untuk aplikasi [Streamly](../viewer/README.md). Di **Koneksi Cepat**, masukkan IP Host atau tautan sekali pakai. Demo loopback tetap terpisah.

## Koneksi langsung dari Viewer

Selama **Remote** aktif, perangkat yang dapat menjangkau layanan dari subnet LAN atau Tailscale yang diizinkan bisa meminta status dan nama komputer macOS sebelum persetujuan sesi. Pemeriksaan ini tidak membuka sesi, meminta akses layar atau memakai token tautan. Matikan **Remote** untuk menghentikan respons status.

Saat **Remote** aktif, Host otomatis membuka TCP 7445 pada setiap alamat LAN dan Tailscale yang memenuhi syarat. Panel hanya menampilkan alamat yang berhasil dibuka. Di [Streamly](../viewer/README.md), masukkan IPv4 dari **Viewer IPs and browser links**. Tidak perlu menyalin tautan. Jika alamat tidak muncul, periksa antarmuka dan pastikan port 7445 tersedia.

Perangkat di subnet LAN yang sama atau di tailnet yang bisa menjangkau Host dapat meminta akses. Periksa IP peminta dan setujui hanya permintaan yang Anda kenali. Permintaan tanpa izin tersimpan menunggu **Allow control** atau **View only** selama 45 detik. **Deny** menolak permintaan dan **Remote Off** menutup semua listener serta memutus sesi. Permintaan pertama lewat IP atau tautan membatalkan tautan yang sudah disalin.

## Browser melalui Wi-Fi, Ethernet atau Tailscale

1. Aktifkan **Remote**. Daftar **Viewer IPs and browser links** menampilkan alamat IPv4 privat Wi-Fi dan Ethernet yang aktif, lalu Tailscale bila tersedia. Gulir daftar bila perlu.
2. Klik ikon salin di kanan alamat tujuan. Tanda centang muncul pada baris yang disalin. Menyalin tautan membuat token untuk browser pada alamat yang dipilih. Setiap alamat memiliki token sendiri.
3. Buka URL lengkap di Chrome atau Chromium pada perangkat tepercaya. Klik **Request access**. Permintaan pertama membatalkan semua tautan untuk sesi itu.
4. Periksa IP peminta di Mac dalam 45 detik. Pilih **Allow control** untuk berbagi layar, mouse dan keyboard, **View only** untuk layar saja atau **Deny** untuk menolak.
5. Saat diminta macOS, buka **System Settings → Privacy & Security**. Aktifkan **Screen & System Audio Recording** untuk Streamly Host dan **Accessibility** bila ingin memberi kontrol. Tanpa izin perekaman, sesi dibatalkan. Tanpa izin kontrol, sesi hanya menampilkan layar. Bila macOS meminta, buka ulang Host dan salin tautan baru.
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

[AGPL-3.0](LICENSE). Host memakai API Streamly RTC 0.1.0 dan [penyedia native RTC](../../../packages/rtc/README.md#lisensi).

## Satu pilihan dari Viewer

Jalankan `./tests/e2e/input-macos.sh` dari akar workspace setelah penyiapan native. Mode `./streamlyhost --input DIREKTORI` menunggu tawaran [Viewer](../viewer/README.md) dalam direktori kosong privat yang sama selama paling lama sepuluh detik. Host mengembalikan tawaran yang diterima beserta jawaban SDP. Host hanya menerima satu kanal bernama `input`. Setelah menerima tiga byte `[1, 1, n]` dengan `n` dari 1 sampai 255, Host menerapkan pilihan lokal dan membalas `[1, 2, n]` lewat RTC. Nomor 17 dan 42 menjadi contoh format aplikasi v1.

Saat terhubung, Host mengirim SPS, PPS dan gambar IDR merah 64 × 64. Ketika pilihan masuk, Host mengirim gambar P yang mengacu pada IDR itu. Nomor ganjil menghasilkan biru dan nomor genap menghasilkan hijau. Contoh memakai `mtu: 60` agar ketiga bentuk paket H.264 muncul dalam satu sesi. Semua gambar acuan tertanam di program.

## Video bernomor

Mode `--video DIREKTORI` memakai satu kanal input v1 dan satu koneksi IPv4 loopback. Dalam 30 detik Host menunggu tawaran, mengirim gambar 00 saat terhubung lalu menerima satu pilihan 17 atau 42. Host menentukan gambar dari isi pesan kanal. Kedua gambar balasan memakai warna yang sama. Perubahan digit berasal dari gambar yang dikirim lewat H.264.

[Contoh tertanam](reference.blood) berisi tiga gambar IDR Baseline dengan SPS dan PPS. Angka putih memakai kisi 12 × 8. Gambar biru 96 × 64 memakai sel 8 piksel. Gambar hijau 120 × 80 memakai sel 10 piksel. Acuan dikodekan sebelumnya dengan x264, profil Baseline, level 3.1, YUV 4:2:0 dan QP 15. Setiap gambar berdiri sendiri. Waktu RTP untuk kedua pilihan sama.

[Cara mencoba dengan Viewer](../viewer/README.md#video-bernomor). Skrip `./tests/e2e/viewer-macos.sh` juga memakai argumen ketiga khusus uji. `late` menunda konfirmasi sambil tetap melakukan poll. `wrong-ack` mengubah nomor konfirmasi, `wrong-picture` menukar gambar, `invalid` mengirim irisan IDR rusak dan `missing` melewatkan gambar balasan. `invalid-late` mengirim irisan rusak lalu menunda konfirmasi selama 400 ms.

## Jendela desktop

API ScreenCaptureKit untuk mencari jendela proses sendiri memerlukan macOS 14.4 atau lebih baru dan SDK yang menyediakan API tersebut. Pengujian memakai macOS 27.3.1 arm64.

Pada macOS arm64 dengan sesi grafis aktif, jalankan `--desktop DIREKTORI` bersama [Viewer](../viewer/README.md#jendela-desktop). Host membuka jendela uji AppKit berisi angka 00 dan penanda yang berpindah setiap 200 ms. ScreenCaptureKit mencari jendela proses sendiri dengan PID dan ID jendela yang sama. Filter membatasi tangkapan ke jendela itu, tanpa kursor, bayangan atau jendela anak. Jika izin tangkapan ditolak atau jendela hilang, Host menghentikan sesi. Host tidak meminta perubahan izin sistem.

VideoToolbox mengodekan gambar 120 × 80 dengan laju maksimum sepuluh gambar per detik. Encoder memproses satu gambar sekaligus. Adapter menyalin SPS, PPS dan satu IDR ke satu slot yang diganti saat gambar baru selesai. Blood meneruskan gambar lewat RTC dengan waktu RTP yang terus meningkat. Pesan `input` v1 untuk 17 atau 42 mengubah angka di jendela dan memicu konfirmasi lewat kanal yang sama. Host menghentikan sesi satu detik kemudian atau saat mencapai batas 30 detik.

Skrip [uji desktop](../../../tests/e2e/desktop-macos.sh) mengatur `STREAMLY_DESKTOP_TEST` khusus pada Host. `deny` menyimulasikan penolakan saat mencari jendela. `close` menutup jendela saat pilihan masuk. `late-picture` menunda perubahan angka 400 ms agar Viewer menerima 00 sesudah klik. `wrong-picture` menukar angka di jendela dan `wrong-ack` mengubah nomor pada tanda terima. `stop-error` menyimulasikan galat pada callback penghentian setelah Viewer menampilkan pilihan. Host tetap melepas keluaran, encoder dan jendela lalu melaporkan kegagalan.

## Build mandiri pada macOS arm64

Gunakan Blood 0.0.23 dan Command Line Tools. Ambil revisi Git streamlyrtc 0.1.0 yang menyertakan header, pustaka statis dan lisensi untuk Mac ini. Ikuti petunjuk penyiapan di README paket RTC. Di package.blood, ganti hanya deklarasi dependensi streamlyrtc. Isi url dengan jalur absolut repo Git dan rev dengan SHA lengkap yang sama untuk kedua aplikasi.

```blood
Dep { name: "streamlyrtc", source: .Git { url: "/lokasi/streamly", rev: "SHA" }, caps: [.Stdio], allow_ffi: true }
```

Jika paket berada di subdirektori, tambahkan `path: "packages/rtc"` di dalam `.Git`. Dari akar aplikasi jalankan perintah berikut dan simpan package.lock bersama manifes.

```sh
blood pkg lock
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
blood build streamlyhost.main --frozen -o /tmp/streamlyhost
```

Pada satu Mac, gunakan direktori privat kosong yang sama untuk `/tmp/streamlyhost --desktop DIR` dan `/tmp/streamlyviewer --desktop DIR 17`. Izinkan perekaman layar untuk Host. Hapus direktori seusai sesi. Signaling desktop v1 memakai offer SDP, salinannya dalam request dan answer SDP. Pesan pilihan v1 di kanal input memakai [1, 1, 17] dan balasan [1, 2, 17]. Versi ini terpisah dari versi pustaka RTC dan mode pengukuran. Jika versi tidak cocok, kembalikan manifes serta lock pasangan yang lulus dan ulangi build.
