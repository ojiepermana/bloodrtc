# Viewer macOS

## Remote Desktop untuk BloodRTC

Di macOS 14 atau lebih baru pada Apple silicon, pasang Command Line Tools dengan Swift 5.9 atau lebih baru. Dari akar repo jalankan:

```sh
./scripts/build-viewer-macos.sh
open ".blood/Remote Desktop.app"
```

1. Di [BloodRTC Host](../host/README.md), aktifkan **Remote**. Lihat IPv4 Wi-Fi atau Ethernet pada subnet yang sama, atau IPv4 Tailscale di tailnet yang sama. Gunakan jaringan tepercaya karena signaling memakai HTTP tanpa TLS.
2. Di **Koneksi Cepat**, ketik IP Host (misalnya `192.168.1.10` atau `100.64.0.5`), lalu klik **Hubungkan**. Izinkan akses jaringan lokal bila diminta. Port `:7445` boleh disertakan. Koneksi langsung memerlukan Host versi ini. Tautan lengkap sekali pakai dari Host lama tetap didukung.
3. Di Host, periksa IP peminta dan pilih **Allow control** atau **View only** dalam 45 detik. Host memerlukan izin perekaman layar dan izin Accessibility untuk kontrol.
4. Klik layar untuk mengetik. Buka **Pengaturan** untuk mengubah FPS, bitrate, arah gulir dan volume. Host menyimpan perubahan dalam mode kontrol. Dalam mode lihat saja, volume hanya berlaku lokal. Aktifkan **System audio** di Host sebelum sesi bila perlu.
5. Gunakan panel kiri untuk berpindah sesi atau **Putuskan** untuk berhenti. Setiap Host melayani satu sesi. Untuk menyambung kembali, masukkan IP yang sama. Untuk Virtual Retina, Anda dapat [menyimpan izin di Host](../host/README.md#akses-otomatis-untuk-viewer-tepercaya). Cocokkan **Kode Viewer** di panel kiri dengan kode pada tombol **Trust** di Host sebelum memberi izin. Koneksi berikutnya lewat IP memakai izin tersimpan. Jika Keychain tidak tersedia atau kunci berubah, persetujuan lokal diperlukan lagi.

Aplikasi SwiftUI memuat [halaman sesi](../host/native/viewer.html) yang dibundel ke WebKit. Swift mengirim SDP ke TCP 7445. LAN memakai UDP langsung. Untuk alamat Tailscale, [TailRoute](mac/TailRoute.swift) meneruskan datagram WebRTC lewat soket loopback ke IP Host dan port UDP yang diumumkan Host agar macOS memilih rute VPN. Rentang 100.64.0.0/10 juga dipakai jaringan lain. Pastikan kedua Mac terhubung ke Tailscale.

Uji integrasi dengan Node.js, dependensi Host dan sesi grafis aktif memakai Host sintetis dan pencatat input pada Mac yang sama. Jalankan bergantian dengan port 7445 kosong.

```sh
node tests/e2e/tailnet.mjs --viewer --lan
node tests/e2e/tailnet.mjs --viewer
node tests/e2e/tailnet.mjs --viewer --link --lan
# Uji akses otomatis dengan kunci sementara dan layar sintetis di port 17445
node tests/e2e/tailnet.mjs --viewer --lan --trust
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
blood build rtchost.main -o .blood/host
blood build rtcviewer.main -o .blood/viewer
dir=$(mktemp -d)
.blood/host --input "$dir" &
host=$!
.blood/viewer "$dir" 23
wait "$host"
rm "$dir/offer" "$dir/request" "$dir/answer"
rmdir "$dir"
```

[AGPL-3.0](LICENSE). Viewer memakai API bloodrtc 0.1.0 dan [penyedia native RTC](../../../packages/rtc/README.md#lisensi).

## Jendela desktop

API ScreenCaptureKit untuk mencari jendela proses sendiri memerlukan macOS 14.4 atau lebih baru dan SDK yang menyediakan API tersebut. Pengujian memakai macOS 27.3.1 arm64.

Gunakan macOS arm64 dengan sesi grafis aktif, SDK macOS dan akses tangkapan jendela uji Host. Setelah menyiapkan dependensi native, jalankan contoh ini dari akar workspace. Tunggu penanda putih berpindah di bawah angka 00, lalu klik 17 atau 42 dalam 30 detik. Jendela sumber Host menampilkan pilihan. Tutup Viewer sesudah konfirmasi muncul.

```sh
blood build rtchost.main -o .blood/host
blood build rtcviewer.main -o .blood/viewer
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

Untuk membandingkan pilihan 17 dengan kondisi normal, skrip mengulang sesi otomatis dengan `RTC_VIEWER_TEST=hold`. Viewer menahan pengambilan gambar selama 700 ms sejak pengiriman pilihan. Skrip memeriksa tanda terima selama jeda, penggantian gambar, waktu RTP hasil terbaru dan hasil pertama yang diambil sesudah jeda, lalu piksel pilihan di Metal. Mode ini hanya aktif dengan argumen pilihan otomatis.

Jalankan `./tests/e2e/desktop-clean-macos.sh` dengan Blood 0.0.23 dan CMake arm64 native di PATH serta akses unduh dependensi. Skrip menyalin sumber ke workspace sementara, menyiapkan HOME dan BLOOD_PKG_CACHE kosong, membatasi PATH ke alat sistem selain Python serta Blood dan CMake, lalu mengambil paket terkunci dan membangun pustaka native. Skrip menjalankan `blood check`, tes tanpa cache putusan dan uji desktop yang sama.

## Video bernomor

Pada macOS arm64 dengan sesi grafis aktif, siapkan dependensi native seperti di atas. Versi pertama Blood UI mengikuti Blood 0.0.23 dalam `package.lock`. Gunakan direktori baru yang privat untuk setiap sesi. Contoh ini menunggu Anda memilih satu tombol dalam 30 detik. Setelah Host mengonfirmasi pilihan dan Viewer memeriksa video, Anda bisa menutup jendela.

```sh
blood build rtchost.main -o .blood/host
blood build rtcviewer.main -o .blood/viewer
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

Jalankan `./tests/e2e/viewer-macos.sh` untuk pengujian otomatis. Bentuk `--video DIREKTORI 17 DIREKTORI_LAIN 42` membuka dua sesi berurutan dalam proses Viewer yang sama. Setiap sesi otomatis memiliki tenggat sepuluh detik. Viewer menyuntikkan klik ke tombol melalui antrean peristiwa jendela. Hanya penangan tombol yang mencatat nomor. Skrip menguji kedua urutan gambar dan konfirmasi, kesalahan video, tanda terima yang salah, gambar hilang, serta penutupan sebelum UI mengambil hasil dekode. Jika gambar balasan gagal didekode, Viewer tetap menunggu konfirmasi sampai diterima, jaringan gagal, jendela ditutup atau tenggat tercapai. Sesi itu tetap gagal. `RTC_VIEWER_TEST=slow` menahan tampilan selama 750 ms dan memeriksa konfirmasi selama jeda. `RTC_VIEWER_TEST=close` menutup jendela segera setelah menyerahkan gambar kedua ke decoder.

## Pengukuran desktop

Anda bisa menjalankan [satu sesi loopback terukur](../../../tests/e2e/measure/README.md) di Mac arm64. Viewer otomatis menunggu pola awal pada jendela miliknya sendiri melalui ScreenCaptureKit, memeriksa konfirmasi dan memeriksa perubahan piksel. Alat Blood menghitung RTT dan waktu perubahan jendela secara terpisah. Mode biasa hanya menjalankan pemeriksaan Metal yang sudah ada.

## Build mandiri pada macOS arm64

Gunakan Blood 0.0.23 dan Command Line Tools. Ambil revisi Git bloodrtc 0.1.0 yang menyertakan header, pustaka statis dan lisensi untuk Mac ini. Ikuti petunjuk penyiapan di README paket RTC. Di package.blood, ganti hanya deklarasi dependensi bloodrtc. Isi url dengan jalur absolut repo Git dan rev dengan SHA lengkap yang sama untuk kedua aplikasi. Viewer juga membutuhkan dependensi ui dari Blood dengan allow_ffi dan callback blood_ui_live_relayout_cb seperti di package.blood. Pertahankan commit UI dalam lock yang sudah diuji.

```blood
Dep { name: "bloodrtc", source: .Git { url: "/lokasi/rtc", rev: "SHA" }, caps: [.Stdio], allow_ffi: true }
```

Jika paket berada di subdirektori, tambahkan `path: "packages/rtc"` di dalam `.Git`. Dari akar aplikasi jalankan perintah berikut dan simpan package.lock bersama manifes.

```sh
blood pkg lock
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
blood build rtcviewer.main --frozen -o /tmp/rtcviewer
```

Pada satu Mac, gunakan direktori privat kosong yang sama untuk `/tmp/rtchost --desktop DIR` dan `/tmp/rtcviewer --desktop DIR 17`. Izinkan perekaman layar untuk Host. Hapus direktori seusai sesi. Signaling desktop v1 memakai offer SDP, salinannya dalam request dan answer SDP. Pesan pilihan v1 di kanal input memakai [1, 1, 17] dan balasan [1, 2, 17]. Versi ini terpisah dari versi pustaka RTC dan mode pengukuran. Jika versi tidak cocok, kembalikan manifes serta lock pasangan yang lulus dan ulangi build.
