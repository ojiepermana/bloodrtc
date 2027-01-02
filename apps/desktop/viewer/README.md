# Streamly untuk macOS

Di macOS 15 atau lebih baru pada Apple silicon, pasang Command Line Tools, Blood dan [dependensi native](../../../packages/rtc/README.md). Dari akar repo jalankan:

```sh
./scripts/build-viewer-macos.sh
open ".blood/Streamly.app"
```

1. Di [Streamly Host](../host/README.md), aktifkan **Remote**. Lihat IPv4 Wi-Fi atau Ethernet pada subnet yang sama, atau IPv4 Tailscale di tailnet yang sama. Gunakan jaringan tepercaya karena signaling memakai HTTP tanpa TLS.
2. Di **Koneksi Cepat**, ketik IP Host (misalnya `192.168.1.10` atau `100.64.0.5`) atau nama perangkat tersimpan, lalu klik **Hubungkan**. Izinkan akses jaringan lokal bila diminta. Port `:7445` boleh disertakan. Untuk tautan sekali pakai, pilih **Di Mac Saya** di menu aplikasi lalu tempel tautan ke **Koneksi Cepat**.
3. Saat Host meminta persetujuan, periksa IP serta fingerprint peminta dan pilih **Allow control** atau **View only** dalam 45 detik. Host memerlukan izin perekaman layar dan izin Accessibility untuk kontrol.
4. Klik layar untuk mengetik. Buka **Pengaturan** untuk mengubah FPS, bitrate, arah gulir dan volume. Host menyimpan perubahan dalam mode kontrol. Dalam mode lihat saja, volume hanya berlaku lokal. Aktifkan **System audio** di Host sebelum sesi bila perlu.
5. Gunakan panel kiri untuk berpindah sesi atau **Putuskan** untuk berhenti. Setiap Host melayani satu sesi. Setelah memilih **Putuskan**, klik IP di **Riwayat** untuk memulai sesi baru.

### Gateway

Gunakan [Streamly Gate](../../gateway/README.md) untuk mengakses beberapa Host dari satu server Linux.

Klik **+** di samping **Streamly Gate**, lalu masukkan nama, IPv4, port HTTPS (bawaan 8443), akun dan kata sandi. Untuk sertifikat mandiri, cocokkan dan salin sidik jari SHA-256 dari terminal server. Viewer menyimpan kata sandi di Keychain dan memuat daftar Host sesuai akses akun. Login baru mengakhiri sesi lain dengan akun yang sama.

Klik nama gateway untuk melipat daftar. Viewer mengingat pilihan ini. Gunakan tombol muat ulang untuk masuk secara manual jika login otomatis dinonaktifkan. Roda gigi membuka **Match Screen**, **Edit Streamly Gate…** dan opsi hapus. Saat mengedit, kata sandi boleh kosong jika alamat, port, sertifikat dan akun tetap sama. Mengganti koneksi menutup sesi gateway tersebut setelah login baru berhasil.

Pilih Host dari daftar. **Dipakai** berarti ada permintaan atau sesi aktif melalui gateway. Untuk pemulihan otomatis, gunakan [Streamly Gate](../../gateway/README.md) yang mendukung identitas Host, cocokkan fingerprint Viewer dan izinkan Auto-connect di Host. Jika jaringan terputus setelah video tampil, biarkan tab tetap terbuka. Viewer mencoba lagi dengan jeda bertahap hingga delapan detik. Menutup tab, penghentian eksplisit oleh Host, perubahan identitas atau pencabutan izin menghentikan pemulihan.

#### Pemilihan jalur dan Wake on LAN

Saat membuka Host melalui Gateway, Viewer mencoba LAN di subnet yang sama, lalu Tailscale jika Host mengumumkan alamatnya. Jika keduanya tidak dapat diverifikasi sebelum permintaan akses, Viewer memakai relay Gateway. Jalur terpilih muncul di bilah status. Perbarui Host untuk dukungan Tailscale ini. Gateway lama tetap menggunakan relay. Persetujuan Host tetap berlaku dan Viewer memerlukan koneksi ke Gateway selama sesi langsung.

Jika ikon daya muncul di samping Host offline, klik untuk mengirim Wake on LAN lewat Gateway. Tunggu status **Online**, lalu pilih Host. Pengiriman paket tidak menjamin perangkat bangun. Host harus pernah terverifikasi di LAN Gateway dan mendukung bangun melalui jaringan.

### Preferensi per Host

Klik ikon penggeser di samping nama Host di sidebar atau **Preferensi Host…** di Pengaturan stream. Pilih Match Screen atau resolusi tetap (1280 × 720, 1440 × 900, 1600 × 900, 1920 × 1080), FPS, bitrate, volume, bisukan audio dan arah gulir. Klik **Simpan**. Pilihan **Ikuti gateway** memakai Match Screen lokal dari roda gigi gateway. **Pulihkan bawaan** mengembalikan pilihan layar ke gateway dan pilihan stream ke Host untuk sesi berikutnya.

Perubahan selama sesi juga dikirim ke gateway secara otomatis. Tunggu sampai pesan penyimpanan hilang sebelum menutup aplikasi. Jika koneksi putus, Viewer mencoba mengirim ulang selama aplikasi terbuka. Setelah login dengan akun yang sama di Viewer lain, preferensi akan dimuat kembali. Login tersebut menutup sesi akun sebelumnya.

Resolusi hanya berlaku di Virtual Retina. Host tetap menentukan izin kontrol dan ketersediaan audio. Dalam mode hanya lihat, volume dan bisu berlaku di Viewer. Dalam mode kontrol, FPS, bitrate, volume dan arah gulir memakai mekanisme pengaturan Host yang juga menyimpan perubahan di Mac Host. Bitrate adalah batas atas untuk penyesuaian otomatis.

### Satu Viewer per Mac

Viewer tetap satu aplikasi meski dibuka dari salinan lain atau build development. Satu Viewer bisa mengelola beberapa sesi Host. Jika Viewer sudah berjalan di akun yang sama, perintah berikut meneruskan IP atau nama perangkat tersimpan ke jendela tersebut. Bila perangkat sudah terhubung, Viewer memilih sesi yang ada.

```sh
".blood/Streamly.app/Contents/MacOS/Streamly" --connect 192.168.1.10
```

`./scripts/build-viewer-macos.sh` otomatis memulai ulang Viewer yang sedang berjalan setelah [build development](../../../README.md#build-development-macos) berhasil. Host tetap berjalan. Jika Viewer sudah ditutup, skrip membiarkannya tertutup. Permintaan koneksi tidak diteruskan ke akun macOS lain.

### Menyambung kembali secara otomatis

Jika jaringan terputus atau Mac Host tidur, biarkan tab sesi terbuka. Untuk sesi IP yang sudah menampilkan video dengan izin **Auto-connect**, Viewer mencoba lagi tanpa batas waktu, dimulai dari IP terakhir. Jeda antarpercobaan bertambah hingga 8 detik. Jika Mac meminta Anda membuka kunci setelah bangun, Viewer menunggu sampai desktop siap. Pilih **Putuskan** atau tutup tab untuk membatalkan.

Pada sesi LAN dengan kedua aplikasi terbaru, Viewer memeriksa kunci publik Host dari jawaban bertanda tangan dan meneruskannya saat restart build. Jika IP lama tidak merespons atau identitasnya berbeda, Viewer mencari fingerprint Host melalui Bonjour di jaringan lokal. Viewer memeriksa tanda tangan baru dengan seluruh kunci publik sebelum mengirim permintaan sesi ke IP baru. Setelah video kembali, alamat baru muncul di tab dan riwayat. Gunakan jaringan tepercaya saat pertama kali terhubung.

Viewer memeriksa rute jaringan dan menandatangani permintaan baru dengan kunci yang sama dari Keychain. Host memeriksa ulang kunci publik dan menentukan layar, kontrol dan audio dari izin yang tersimpan. Clipboard tetap memerlukan persetujuan per sesi. Jika Bonjour diblokir saat IP berubah, IP Tailscale berubah, identitas tidak tersedia, atau izin dicabut, sambungkan secara manual. Sesi dengan tautan sekali pakai, izin **Ask each time**, sesi yang sudah berakhir dan entri riwayat lain tidak dibuka otomatis.

Pemulihan yang sama berlaku ketika skrip build memulai ulang Host atau Viewer. Saat Viewer dimulai ulang oleh skrip, daftar IP sesi aktif dan sesi yang sedang menunggu, pilihan tab dan kunci publik diteruskan lewat berkas sementara sekali pakai di akun macOS ini.

### Fingerprint Viewer dan izin tersimpan

Saat dibuka, Streamly membaca kunci P-256 dari Keychain akun macOS. Jika belum ada, Viewer membuat dan menyimpannya di Mac ini. **Fingerprint Viewer** di bagian bawah panel kiri menampilkan 16 karakter awal SHA-256 kunci publik. Klik untuk menyalinnya. Saat Viewer menandatangani permintaan, kode juga muncul di layar tunggu. Kunci privat tetap di Mac Viewer.

Cocokkan semua karakter dengan kode pada tombol **Trust** sebelum [mengizinkan akses otomatis di Host](../host/README.md#akses-otomatis-untuk-viewer-tepercaya). Koneksi IP dari **Koneksi Cepat**, perangkat tersimpan, favorit, dan riwayat memakai identitas yang sama. Host memeriksa tanda tangan untuk setiap permintaan. Hanya izin otomatis yang telah disetujui di Host yang berlaku untuk sesi selanjutnya. Jika kunci berubah atau Keychain tidak tersedia, Host meminta persetujuan lagi. Setelah Keychain tersedia, buka ulang Viewer. Tautan sekali pakai selalu membutuhkan persetujuan lokal.

### Match Screen

Gunakan **Virtual Retina** saat menyetujui sesi di Host. Buka **Pengaturan stream** di Viewer untuk mengubah **Match Screen**. Pilihan ini aktif secara bawaan dan diingat di Mac Viewer. Perubahan ukuran berlaku setelah menutup pengaturan dan ukuran jendela stabil selama 400 ms.

- Dalam layar penuh, Host mengikuti resolusi logis layar yang menampilkan Viewer. Sidebar dan toolbar tidak mengurangi ukuran yang diminta. Contohnya, layar 1710 × 1107 poin menghasilkan video Retina 3420 × 2214 piksel.
- Dalam jendela biasa, Host mengikuti ukuran area video. Untuk jendela kecil, Viewer menjaga rasio dan memperbesar permintaan sampai minimal 960 × 640 poin.
- Saat **Match Screen** nonaktif, layar virtual memakai 1440 × 900 poin. Mode **Main display** selalu mempertahankan resolusi monitor fisik Host.

Host menerapkan skala Retina 2× satu kali. Untuk ukuran besar, Host menyesuaikan resolusi agar sisi panjang maksimal 3840 piksel dan jumlah piksel tidak melebihi 4K UHD.

### Wake on LAN

1. Di Host, aktifkan **Remote** dan [**Wake on LAN**](../host/README.md#sleep-login-dan-wake-on-lan). Biarkan aplikasi Host berjalan saat Mac tidur.
2. Dengan kedua aplikasi terbaru, hubungkan lewat IP LAN sekali dan pilih **Trust … for auto-connect** di Host. Tunggu sampai video tampil. Viewer menyimpan alamat MAC adaptor LAN yang dipakai sesi bersama kunci publik Host. Ulangi langkah ini jika mengganti adaptor atau alamat MAC.
3. Saat Mac tidur, pilih **Wake on LAN** di baris perangkat tersimpan. Di jendela sempit, gunakan ikon daya. Viewer mengirim satu paket UDP ke alamat broadcast subnet lokal pada port 9. Kedua Mac harus berada di LAN yang sama. Tombol ini tidak tersedia untuk Tailscale.
4. Viewer menunggu Host siap, memeriksa fingerprint, lalu menyambung dengan izin yang masih berlaku. Jika layar terkunci, buka kunci di Host. Pilih **Putuskan** untuk membatalkan penantian. Jika Host sebelumnya memilih **Stop Sharing**, mulai sesi secara manual.

Status paket terkirim hanya menunjukkan keberhasilan pengiriman lokal. Dukungan bangun bergantung pada Mac, adaptor, sumber daya, dan jaringan. Saat IP Host berubah setelah bangun, Viewer dapat menemukan kembali Host melalui Bonjour.

### Pembaruan IP perangkat tersimpan

Setelah video pertama tampil melalui koneksi IP LAN yang ditandatangani, Viewer menyimpan kunci publik Host bersama perangkat di `directory.json`. Perangkat lama yang belum memiliki kunci perlu dihubungkan sekali dari daftar perangkat. Gunakan alamat yang benar di jaringan tepercaya.

Selama Viewer terbuka, termasuk ketika tidak ada tab sesi, Viewer mencari Host melalui Bonjour saat aplikasi dibuka dan sekitar setiap 15 detik. Jika Host pindah alamat, Viewer memeriksa tanda tangan respons status dengan kunci lengkap sebelum memperbarui IP. Nama, grup dan favorit tetap tersimpan. Pemeriksaan ini tidak meminta akses desktop. Jika Host tidur, Remote mati atau Bonjour tidak tersedia, alamat terakhir tetap disimpan. Menghapus perangkat menghentikan pencarian untuk perangkat itu. Mengedit IP secara manual melepaskan kaitan dengan kunci sebelumnya.

### Riwayat dan status Host

Viewer menyimpan 20 IP LAN dan Tailscale terakhir yang berhasil memutar video, diurutkan dari yang terbaru. Riwayat tersimpan di preferensi lokal macOS tanpa token tautan. Untuk menghapus satu alamat, pilih **Di Mac Saya** lalu klik **×** di samping perangkat pada bagian **Riwayat**. Untuk mencabut izin, gunakan panel Host.

Viewer memeriksa layanan Streamly pada setiap IP di riwayat lalu mengulanginya setiap 15 detik. **Online** berarti Host menjawab, meskipun mungkin sedang melayani sesi lain. **Perlu login** berarti layanan siaga LAN melaporkan bahwa pengguna telah keluar. Masuk ke akun macOS di Host lalu hubungkan lagi. **Offline** berarti layanan tidak terjangkau, misalnya saat Remote dimatikan. Nama terakhir tetap tersimpan sampai perangkat dihapus dari riwayat.

### Pemakaian

Host dan Viewer memakai paket `ui` dari Blood. [Antarmuka Viewer](workspace_view.blood) mengatur jendela, Koneksi Cepat, riwayat dan pemilihan sesi. Klik **Ciutkan panel** di bawah sidebar untuk memperluas area video. Klik ikon yang sama untuk menampilkan kembali nama perangkat.

[Receiver Streamly RTC](stream.blood) menjalankan ICE, DTLS, SRTP dan kanal input SCTP pada tugas terpisah. [Adapter macOS](mac/Session.swift) memilih alamat lokal sesuai rute IPv4 dan mengirim SDP lewat TCP 7445. Media dan kontrol memakai UDP langsung pada LAN atau Tailscale. Pastikan kedua Mac terhubung ke tailnet yang sama untuk IP Tailscale. Rentang 100.64.0.0/10 juga dipakai jaringan lain.

[VideoToolbox](native/playback.m) mendekode H.264 ke pixel buffer Metal. [Blood UI](stream_view.blood) menampilkan video, tombol layar penuh dan pengaturan stream. AVFoundation mendekode dan memutar Opus hanya untuk sesi yang dipilih. Halaman HTML hanya dipakai oleh klien browser.

Secara default, klik video untuk mengarahkan keyboard ke Host. Klik kiri, kanan, tengah, seret dan gulir mengikuti area gambar. [Kontrol](stream_input.blood) memakai kode tombol fisik macOS dan pemetaan teks ASCII standar AS. Saat indikator **Keyboard ke Host** muncul, Cmd+C dan Cmd+V memakai papan klip Host. Untuk berbagi clipboard dengan Mac lokal, aktifkan sinkronisasi clipboard di toolbar. Viewer meminta macOS menyerahkan Cmd+Tab selama fokus ada di video. Jika macOS tetap mengambil pintasan itu, klik **Cmd+Tab** di toolbar. Tekan **Ctrl+Option+Esc** atau klik di luar video untuk mengembalikan keyboard ke Mac lokal.

### Immersive Mode

Buka **Settings…** (Cmd+,) di Viewer atau pilih **Immersive Mode** di pengaturan sesi kontrol. Viewer menyimpan pilihan di Mac ini. Mode berlaku saat video aktif, jendela Viewer berada di depan, dan Host sudah memberi izin kontrol.

- **Nonaktif** mengikuti perilaku klik video di atas.
- **Keyboard** langsung mengarahkan ketikan ke Host. Kursor bebas bergerak dan klik di luar video dalam jendela Viewer tidak melepas keyboard.
- **Mouse** membatasi kursor ke area video dan mengarahkan klik, seret, dan gulir ke Host. Keyboard tetap lokal.
- **Keyboard dan Mouse** mengunci keduanya.

Tekan **Ctrl+Option+Esc** untuk melepas kunci tanpa mengubah pilihan. Klik video untuk mengunci lagi. Saat keyboard terkunci, pintasan aplikasi seperti Cmd+, dikirim ke Host. Lepas kunci sebelum membuka pengaturan lokal lewat pintasan. Kunci juga dilepas ketika jendela kehilangan fokus atau sesi berakhir. Sesi kontrol baru memakai pilihan yang tersimpan. Beberapa pintasan sistem tetap ditangani macOS.

Gunakan Host dan Viewer terbaru untuk IME. Pilih sumber input di Viewer, klik posisi pengetikan di video, lalu pilih kandidat. Teks sementara muncul di bagian bawah Viewer. Hanya teks yang sudah dikonfirmasi yang dikirim melalui kanal input Streamly. Host lama tetap menerima tombol fisik tanpa fitur IME.

Saat berpindah sesi, membuka pengaturan atau kehilangan fokus, Viewer melepas tombol yang ditahan. Mode **Hanya lihat** memblokir input dan perubahan pengaturan di Host.

### Clipboard dua arah

1. Hubungkan Viewer dan Host versi terbaru dengan izin kontrol. Klik **Sinkron clipboard** di toolbar Viewer, lalu pilih **Sync text, images, files and folders ⇄** di Host. Dengan versi lama, pilihan yang tersedia mengikuti kemampuan kedua aplikasi.
2. Setelah muncul **Clipboard · Aktif**, salin dengan Cmd+C di salah satu Mac. Tunggu sampai status kembali menjadi **Clipboard · Aktif** sebelum menempel dengan Cmd+V di Mac lain. Klik video sebelum menempel ke Host. Tekan Ctrl+Option+Esc untuk kembali memakai pintasan lokal.
3. Klik **Batal** pada indikator persentase di Viewer atau **Cancel** di Host untuk membatalkan transfer file atau folder tanpa mematikan sinkronisasi. Klik **Clipboard · Aktif** di Viewer atau **Stop clipboard sync** di Host untuk berhenti menyinkronkan. Kembali ke halaman utama, berpindah sesi, atau memutus koneksi juga menghentikan sinkronisasi.

Salinan baru dari semua aplikasi ikut tersinkron, termasuk saat Viewer berada di latar belakang. Hentikan sinkronisasi sebelum menyalin informasi pribadi. Isi lama dan salinan yang ditandai rahasia atau sementara oleh aplikasi dilewati.

- Teks tanpa format mendukung hingga 64 KiB UTF-8.
- Salin gambar dari editor untuk menempel gambar langsung. PNG dan TIFF dikirim sebagai PNG hingga 24 megapiksel dan 16 MiB.
- Pilih satu atau beberapa file dan folder di Finder. Folder bertingkat, folder kosong, dan file tersembunyi di dalam folder ikut disalin. Hindari menyalin folder yang berisi data pribadi. Symlink, file khusus, nama tersembunyi pada pilihan teratas, dan nama duplikat di tujuan dapat menggagalkan transfer.
- Jika kedua aplikasi mendukung folder, file dikirim bertahap melalui Streamly tanpa batas 16 MiB atau 32 file. Pastikan ruang sementara di Mac tujuan cukup. Persentase menghitung data dan entri folder yang diproses. Menyalin item baru saat transfer berjalan membatalkan transfer sebelumnya. Untuk pasangan aplikasi versi lama yang mendukung file, batas lama 16 MiB dan 32 file tetap berlaku.
- File diterima dalam direktori sementara dengan nama dan isi asli, tanpa izin eksekusi atau metadata asli. Tempel ke tujuan sebelum menyalin file lain. Jika transfer gagal, clipboard tujuan dapat tetap berisi salinan sebelumnya.

### Drag and drop dua arah

Gunakan Viewer dan Host terbaru dalam sesi **Allow control**. Sinkronisasi clipboard boleh tetap mati. Hanya sesi yang dipilih di Viewer yang bisa mengirim dan menerima kiriman.

Buka Finder di kedua Mac. Pastikan Host memiliki izin **Accessibility** dan jendela Finder remote terlihat di video. Tutup pengaturan stream agar area video menerima seretan.

1. **Lokal ke remote** — Seret satu atau beberapa file dan folder dari Finder lokal. Lepas di area kosong folder yang terbuka di Finder remote atau di ikon folder tujuan. Periksa nama folder di panel Host lalu pilih **Accept** atau **Decline**.
2. **Remote ke lokal** — Pilih file dan folder di Finder remote dengan **Cmd + klik** atau **Shift + klik**. Lepas tombol pengubah, lalu seret salah satu item terpilih hingga kursor keluar dari area video. Periksa jumlah item di Viewer, lalu lepas di folder tujuan di Finder lokal. Host mengirim nama dan jenis item untuk ikon seret. Host memilih **Accept** sekali untuk seluruh pilihan. Progres dan pembatalan berlaku untuk semua item. Selama kursor tetap di dalam video, seretan tetap mengontrol desktop remote.
3. Lihat progres di kedua aplikasi. Klik **Batal** di Viewer atau **Cancel** di Host untuk menghentikan transfer. Permintaan persetujuan kedaluwarsa setelah 60 detik. Berpindah sesi atau memutus koneksi membatalkan kiriman yang belum selesai.

Hasil langsung masuk ke folder tujuan. Klik **Lihat di Finder** atau **Show in Finder** untuk menemukannya. Jika Finder tidak memberikan lokasi yang jelas, buka folder tujuan dalam tampilan ikon lalu coba lagi. Nama yang sudah ada tidak ditimpa. Jika transfer gagal, periksa nama, izin akses folder, dan ruang kosong.

Pengiriman dari kartu sesi Host ke Viewer tetap tersedia. Seret dari Finder di Mac Host ke kartu tersebut dan pilih **Terima** di Viewer untuk menyimpan ke `~/Downloads/Streamly/`. Gunakan kedua aplikasi terbaru agar seluruh pilihan ikut terkirim. Versi lama yang hanya mendukung pengiriman ke Downloads tetap memakai cara lama.

Transfer mendukung banyak file, folder bertingkat dan folder kosong. File tersembunyi di dalam folder ikut terkirim. Periksa isinya sebelum menyeret folder. Symlink dan file khusus tidak didukung. Hanya satu kiriman drag and drop yang dapat berjalan dalam satu sesi pada satu waktu. Berkas sumber tetap di tempatnya.

### Pengujian

Uji integrasi dengan Node.js, dependensi Host dan sesi grafis aktif memakai Host sintetis dan pencatat input pada Mac yang sama. Jalankan bergantian dengan port 17445 kosong. Tes memeriksa piksel Metal, dekode audio, persetujuan, pengaturan dan input tanpa mengirim event ke desktop sistem.

```sh
node tests/e2e/tailnet.mjs --viewer --lan
node tests/e2e/tailnet.mjs --viewer
node tests/e2e/tailnet.mjs --viewer --link --lan
# Periksa paket Wake on LAN dengan penerima UDP lokal dan pulihkan video
node tests/e2e/tailnet.mjs --viewer --lan --wake
# Uji akses otomatis dan pencarian Bonjour dari IP lama dengan kunci sementara
node tests/e2e/tailnet.mjs --viewer --lan --trust
# Putuskan Host sintetis, simulasikan layar terkunci, lalu periksa video dan Stop sharing
node tests/e2e/tailnet.mjs --viewer --lan --recovery
# Uji jendela Blood UI dengan layar aktif dan Host sintetis di port 17445
node tests/e2e/tailnet.mjs --workspace --lan
node tests/e2e/tailnet.mjs --workspace
```

## Demo loopback Blood

Viewer Blood mengirim satu pilihan melalui kanal `input` yang andal dan berurutan. Contoh ini memakai IPv4 loopback pada satu Mac. Nomor pilihan harus 1 sampai 255. Versi aplikasi v1 memakai tiga byte `[1, 1, n]` untuk pilihan dan `[1, 2, n]` untuk konfirmasi. Viewer hanya menerima konfirmasi dengan nomor yang dikirim.

Viewer menunggu kanal terbuka dan gambar awal yang cocok sebelum mengirim pilihan. Setelah setiap poll, Viewer mengambil frame H.264 lewat `take_receiver_frame` dan memeriksa byte Annex B, waktu RTP serta penanda keyframe. Acuan awal berisi SPS, PPS dan IDR merah. Gambar P biru mengikuti pilihan ganjil dan P hijau mengikuti pilihan genap. Konfirmasi dan gambar P boleh tiba dalam urutan mana pun. Viewer melaporkan sukses setelah keduanya cocok. Pemeriksaan berlangsung pada data terenkode tanpa dekode atau tampilan.

Dari akar workspace, sediakan Blood 0.0.23 dan [dependensi native](../../../packages/rtc/README.md). Skrip membangun dua program dan mencocokkan pilihan 17 lalu 42 dalam dua sesi.

```sh
./scripts/prepare-rtc.sh
blood check
blood test
./tests/e2e/input-macos.sh
```

Untuk mencoba nomor lain, gunakan direktori privat baru untuk satu sesi. Keduanya harus berjalan pada saat yang sama. Setiap proses punya tenggat sepuluh detik. Berkas sementara hanya berisi tawaran SDP, salinan tawaran dari Host dan jawaban SDP. Hapus berkas setelah kedua proses selesai karena SDP berisi kredensial ICE.

```sh
mkdir -p .blood
blood build streamlyhost.main -o .blood/host
blood build streamlyviewer.main -o .blood/viewer
dir=$(mktemp -d)
.blood/host --input "$dir" &
host=$!
.blood/viewer "$dir" 23
wait "$host"
rm "$dir/offer" "$dir/request" "$dir/answer"
rmdir "$dir"
```

[AGPL-3.0](LICENSE). Viewer memakai API Streamly RTC 0.1.0 dan [penyedia native RTC](../../../packages/rtc/README.md#lisensi).

## Jendela desktop

API ScreenCaptureKit untuk mencari jendela proses sendiri memerlukan macOS 14.4 atau lebih baru dan SDK yang menyediakan API tersebut. Pengujian memakai macOS 27.3.1 arm64.

Gunakan macOS arm64 dengan sesi grafis aktif, SDK macOS dan akses tangkapan jendela uji Host. Setelah menyiapkan dependensi native, jalankan contoh ini dari akar workspace. Tunggu penanda putih berpindah di bawah angka 00, lalu klik 17 atau 42 dalam 30 detik. Jendela sumber Host menampilkan pilihan. Tutup Viewer sesudah konfirmasi muncul.

```sh
blood build streamlyhost.main -o .blood/host
blood build streamlyviewer.main -o .blood/viewer
dir=$(mktemp -d)
.blood/host --desktop "$dir" &
host=$!
.blood/viewer --desktop "$dir"
wait "$host"
rm "$dir/offer" "$dir/request" "$dir/answer"
rmdir "$dir"
```

Viewer desktop meminta hasil terbaru dari RTC saat decoder siap. Tugas jaringan tetap melakukan poll selama dekode dan presentasi berlangsung. Viewer memeriksa kedua posisi penanda pada angka 00 dari hasil render Metal sebelum mengaktifkan tombol. Gambar 00 yang tiba sesudah klik masih boleh muncul selama menunggu video pilihan. Viewer memerlukan gambar 120 × 80 dengan kedua digit yang cocok dan balasan biner untuk nomor yang sama. Video dan pesan memakai satu sesi WebRTC IPv4 loopback. Hanya SDP yang masuk ke direktori privat.

Jalankan `./tests/e2e/desktop-macos.sh` untuk dua pilihan otomatis dan kasus kegagalan. Bentuk `--desktop DIREKTORI 17` mengirim klik uji melalui antrean peristiwa jendela dengan tenggat sepuluh detik. Setiap sesi membuka direktori privat baru. Skrip memeriksa program arm64, dependensi, proses aktif, isi direktori, serta pemakaian ulang kedua port UDP sesudah sesi berakhir.

Untuk membandingkan pilihan 17 dengan kondisi normal, skrip mengulang sesi otomatis dengan `STREAMLY_VIEWER_TEST=hold`. Viewer menahan pengambilan gambar selama 700 ms sejak pengiriman pilihan. Skrip memeriksa tanda terima selama jeda, penggantian gambar, waktu RTP hasil terbaru dan hasil pertama yang diambil sesudah jeda, lalu piksel pilihan di Metal. Mode ini hanya aktif dengan argumen pilihan otomatis.

Jalankan `./tests/e2e/desktop-clean-macos.sh` dengan Blood 0.0.23 dan CMake arm64 native di PATH serta akses unduh dependensi. Skrip menyalin sumber ke workspace sementara, menyiapkan HOME dan BLOOD_PKG_CACHE kosong, membatasi PATH ke alat sistem selain Python serta Blood dan CMake, lalu mengambil paket terkunci dan membangun pustaka native. Skrip menjalankan `blood check`, tes tanpa cache putusan dan uji desktop yang sama.

## Video bernomor

Pada macOS arm64 dengan sesi grafis aktif, siapkan dependensi native seperti di atas. Versi pertama Blood UI mengikuti Blood 0.0.23 dalam `package.lock`. Gunakan direktori baru yang privat untuk setiap sesi. Contoh ini menunggu Anda memilih satu tombol dalam 30 detik. Setelah Host mengonfirmasi pilihan dan Viewer memeriksa video, Anda bisa menutup jendela.

```sh
blood build streamlyhost.main -o .blood/host
blood build streamlyviewer.main -o .blood/viewer
dir=$(mktemp -d)
.blood/host --video "$dir" &
host=$!
.blood/viewer --video "$dir"
wait "$host"
rm "$dir/offer" "$dir/request" "$dir/answer"
rmdir "$dir"
```

Host mengirim gambar 00 berwarna biru (96 × 64). Pilih 17 atau 42. Latar video berubah hijau (120 × 80). Viewer memeriksa 96 sel termasuk bentuk kedua angka dari hasil Metal pada persegi panjang video. Blood UI menjalankan `flush_sync` lalu `read_pixels` untuk merender ulang pengajuan jendela yang sama ke tekstur yang bisa dibaca GPU. Kontrol berada di luar area uji. Viewer memerlukan gambar yang cocok serta balasan persis `[1, 2, n]` dalam urutan mana pun. Pemeriksaan ini menguji hasil render, tanpa mengukur kapan panel fisik menampilkan gambar.

Satu tugas Blood memiliki RTC dan meneruskan frame melalui antrean berkapasitas satu. Viewer menerima satu SPS, PPS dan IDR per gambar, sampai 64 KiB. Adapter membuat salinan CoreMedia sebelum kembali dari FFI. Tiap gambar memakai sesi dekode VideoToolbox baru agar perubahan SPS dan ukuran langsung berlaku. Pekerja native memegang referensi sendiri sampai dekode selesai. UI mengikat BGRA sebagai tekstur eksternal Metal melalui `PixelBuffer`. Blood UI menahan buffer sampai GPU selesai. Penutupan melepas slot, membatalkan polling dan mengosongkan antrean. Pekerjaan dekode yang masih berjalan hanya memegang data miliknya.

Jalankan `./tests/e2e/viewer-macos.sh` untuk pengujian otomatis. Bentuk `--video DIREKTORI 17 DIREKTORI_LAIN 42` membuka dua sesi berurutan dalam proses Viewer yang sama. Setiap sesi otomatis memiliki tenggat sepuluh detik. Viewer menyuntikkan klik ke tombol melalui antrean peristiwa jendela. Hanya penangan tombol yang mencatat nomor. Skrip menguji kedua urutan gambar dan konfirmasi, kesalahan video, tanda terima yang salah, gambar hilang, serta penutupan sebelum UI mengambil hasil dekode. Jika gambar balasan gagal didekode, Viewer tetap menunggu konfirmasi sampai diterima, jaringan gagal, jendela ditutup atau tenggat tercapai. Sesi itu tetap gagal. `STREAMLY_VIEWER_TEST=slow` menahan tampilan selama 750 ms dan memeriksa konfirmasi selama jeda. `STREAMLY_VIEWER_TEST=close` menutup jendela segera setelah menyerahkan gambar kedua ke decoder.

## Pengukuran desktop

Anda bisa menjalankan [satu sesi loopback terukur](../../../tests/e2e/measure/README.md) di Mac arm64. Viewer otomatis menunggu pola awal pada jendela miliknya sendiri melalui ScreenCaptureKit, memeriksa konfirmasi dan memeriksa perubahan piksel. Alat Blood menghitung RTT dan waktu perubahan jendela secara terpisah. Mode biasa hanya menjalankan pemeriksaan Metal yang sudah ada.

## Build mandiri pada macOS arm64

Gunakan Blood 0.0.23 dan Command Line Tools. Ambil revisi Git streamlyrtc 0.1.0 yang menyertakan header, pustaka statis dan lisensi untuk Mac ini. Ikuti petunjuk penyiapan di README paket RTC. Di package.blood, ganti hanya deklarasi dependensi streamlyrtc. Isi url dengan jalur absolut repo Git dan rev dengan SHA lengkap yang sama untuk kedua aplikasi. Viewer juga membutuhkan dependensi ui dari Blood dengan allow_ffi dan callback blood_ui_live_relayout_cb seperti di package.blood. Pertahankan commit UI dalam lock yang sudah diuji.

```blood
Dep { name: "streamlyrtc", source: .Git { url: "/lokasi/streamly", rev: "SHA" }, caps: [.Stdio], allow_ffi: true }
```

Jika paket berada di subdirektori, tambahkan `path: "packages/rtc"` di dalam `.Git`. Dari akar aplikasi jalankan perintah berikut dan simpan package.lock bersama manifes.

```sh
blood pkg lock
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
blood build streamlyviewer.main --frozen -o /tmp/streamlyviewer
```

Pada satu Mac, gunakan direktori privat kosong yang sama untuk `/tmp/streamlyhost --desktop DIR` dan `/tmp/streamlyviewer --desktop DIR 17`. Izinkan perekaman layar untuk Host. Hapus direktori seusai sesi. Signaling desktop v1 memakai offer SDP, salinannya dalam request dan answer SDP. Pesan pilihan v1 di kanal input memakai [1, 1, 17] dan balasan [1, 2, 17]. Versi ini terpisah dari versi pustaka RTC dan mode pengukuran. Jika versi tidak cocok, kembalikan manifes serta lock pasangan yang lulus dan ulangi build.
