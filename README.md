# Streamly

Streamly memungkinkan Anda melihat dan mengendalikan Mac dari Mac lain atau browser melalui WebRTC. Anda bisa terhubung langsung lewat LAN atau Tailscale. Untuk mengakses beberapa Mac dari satu dashboard web, gunakan Streamly Gate untuk Linux.

| Komponen | Kegunaan |
| --- | --- |
| [Streamly Host](apps/desktop/host/README.md) | Berbagi satu layar fisik atau virtual, menyetujui akses, dan mengatur audio serta kontrol. |
| [Streamly](apps/desktop/viewer/README.md) | Mengelola beberapa sesi dari satu Mac, menyimpan perangkat, serta berbagi clipboard dan berkas. |
| [Streamly Gate untuk Linux](apps/gateway/README.md) | Menyediakan dashboard HTTPS, mengatur akses pengguna ke Host, dan meneruskan trafik WebRTC. |
| [Streamly RTC](packages/rtc/README.md) | Mengirim dan menerima media serta pesan DataChannel dari aplikasi Blood. |

## Tampilan aplikasi macOS

Tangkapan layar berikut memakai nama perangkat dan alamat jaringan contoh.

<p align="center">
  <a href="docs/screenshots/host.png"><img src="docs/screenshots/host.png" width="32%" alt="Streamly Host menampilkan status Ready, pilihan jaringan, dan pengaturan audio serta video"></a>
  <a href="docs/screenshots/viewer.png"><img src="docs/screenshots/viewer.png" width="66.7%" alt="Viewer Streamly menampilkan Koneksi Cepat, daftar perangkat, dan status koneksi"></a>
</p>

**Streamly Host** di kiri dan **Streamly (Viewer)** di kanan. Klik gambar untuk memperbesar.

## Memperbarui instalasi lama

Tutup aplikasi lama di kedua Mac dan nonaktifkan layanan status lama jika pernah diaktifkan. Perbarui Streamly, Streamly Host, dan Streamly Gate bersama. Versi baru memakai Bonjour `_streamly._tcp` dan protokol identitas baru.

Streamly memakai ID `local.streamly.viewer`, Streamly Host memakai `local.streamly.host`, dan layanan status memakai `local.streamly.standby`. Aplikasi tidak membaca preferensi, riwayat, atau entri Keychain dari ID lama. Data lama tetap tersimpan. Atur ulang akses layar dan kontrol jika diminta, tambahkan kembali perangkat dan akun, lalu cocokkan fingerprint sebelum memberi izin otomatis. Untuk Linux, ikuti [panduan pemasangan Streamly Gate](apps/gateway/README.md#memasang-sebagai-service-systemd).

## Koneksi pertama

Gunakan dua Mac di subnet IPv4 yang sama atau di satu jaringan Tailscale. Siapkan [aplikasi dari kode sumber](#build-development-macos) jika belum terpasang. Untuk mencoba dari browser, Anda hanya perlu memasang Host.

> Gunakan jaringan tepercaya. Koneksi langsung memakai HTTP tanpa TLS untuk menyiapkan sesi. Jangan membuka port Host langsung ke internet.

1. Di Mac yang akan dibagikan, buka **Streamly Host**. Aktifkan **Remote** dan cari alamat IPv4 di panel **Share This Mac**.
2. Di Mac kedua, buka **Streamly**. Masukkan IP Host di **Koneksi Cepat**, lalu pilih **Hubungkan**. Untuk Chrome atau Chromium, salin tautan dari baris jaringan di Host, buka tautan lengkap, lalu pilih **Request access**.
3. Di Host, periksa alamat peminta dan pilih **View only** atau **Allow control** dalam 45 detik. Di **System Settings → Privacy & Security**, izinkan **Screen & System Audio Recording** untuk Host. Kontrol mouse dan keyboard juga memerlukan **Accessibility**.
4. Setelah video tampil, klik layar untuk mengetik jika kontrol diizinkan. Di Viewer macOS, tekan **Ctrl+Option+Esc** untuk mengembalikan kontrol ke Mac lokal. Pilih **Putuskan** di Viewer atau **Stop Sharing** di Host untuk mengakhiri sesi.

Setiap Host melayani satu sesi pada satu waktu. Untuk sesi browser berikutnya, [salin tautan baru](apps/desktop/host/README.md#browser-melalui-wi-fi-ethernet-atau-tailscale).

### Menyambung kembali

Untuk akses rutin dari Viewer macOS, cocokkan **Fingerprint Viewer** dengan kode pada tombol **Trust** di Host sebelum memilih [**Trust … for auto-connect**](apps/desktop/host/README.md#akses-otomatis-untuk-viewer-tepercaya). Biarkan tab sesi terbuka agar Viewer [menyambung kembali](apps/desktop/viewer/README.md#menyambung-kembali-secara-otomatis) setelah jaringan pulih atau aplikasi dimulai ulang oleh skrip build. Jika IP LAN berubah, Viewer dapat mencari Host lewat Bonjour dan memeriksa kunci publiknya.

[Wake on LAN](apps/desktop/viewer/README.md#wake-on-lan) memerlukan satu sesi LAN tepercaya sebelumnya, perangkat yang mendukungnya, dan kedua Mac di LAN yang sama. Fitur ini tidak tersedia lewat Tailscale. Jika layar terkunci, buka kunci di Host. Setelah logout, [layanan status opsional](apps/desktop/host/README.md#sleep-login-dan-wake-on-lan) hanya memberi tahu Viewer bahwa pengguna perlu login.

## Build development macOS

Untuk menjalankan kedua aplikasi, gunakan macOS 15 atau lebih baru di Apple silicon. Siapkan Blood 0.0.23, Xcode Command Line Tools, Perl, CMake, `curl`, dan `shasum`. Jalankan dari akar repositori.

```sh
./scripts/prepare-rtc.sh
./scripts/build-host-macos.sh
./scripts/build-viewer-macos.sh
```

Jalankan hanya skrip build yang diperlukan di masing-masing Mac setelah menyiapkan dependensi. [Skrip penyiapan](scripts/prepare-rtc.sh) memeriksa SHA-256 arsip OpenSSL, libSRTP, dan usrsctp sebelum membangunnya di `packages/rtc/.rtc-deps/`.

Skrip build memverifikasi bundle dan menyalinnya ke `.blood/` serta `~/Development/apps/`. Aplikasi yang sedang berjalan di akun ini akan dimulai ulang setelah build berhasil. Jika aplikasi masih tertutup, buka dari Finder atau jalankan perintah yang sesuai.

```sh
open "$HOME/Development/apps/Streamly Host.app"
open "$HOME/Development/apps/Streamly.app"
```

Gunakan `STREAMLY_BUILD_ONLY=1` di depan perintah build jika tidak ingin menyalin atau memulai ulang aplikasi. Untuk distribusi, lihat [skrip rilis DMG](scripts/release-macos.sh).

## Streamly Gate untuk Linux

Tempatkan Gateway di subnet IPv4 yang sama dengan Host. Setelah menyiapkan [alat build Linux](apps/gateway/README.md#membangun-di-linux), pilih target sesuai arsitektur server.

```sh
./apps/gateway/build.sh --target linux-x86_64
```

Untuk ARM64, gunakan `--target linux-arm64`. Salin biner `streamly-gate` dari direktori target di `dist/` ke server. Dashboard WebAssembly dan viewer sudah disertakan. Jalankan `./streamly-gate` dari direktori yang dapat ditulis untuk mode manual atau `./streamly-gate install` untuk memasang layanan systemd. Ikuti [panduan Gateway](apps/gateway/README.md) untuk menyiapkan akun, sertifikat, port TCP dan UDP, serta akses ke Host.

## Pengembangan dan pengujian

Setelah dependensi native siap, jalankan pemeriksaan workspace dari akar repositori.

```sh
blood check
blood test
```

| Yang ingin diuji | Perintah |
| --- | --- |
| Video H.264 dan balasan input antara dua proses lokal | `./tests/e2e/input-macos.sh` |
| Tangkapan jendela dan kontrol di sesi grafis macOS | `./tests/e2e/desktop-macos.sh` |
| Restart aplikasi setelah build | `./tests/e2e/publish-macos.sh` |
| Penyambungan ulang Viewer tepercaya di LAN | `node tests/e2e/tailnet.mjs --viewer --lan --trust` |
| Paket Streamly RTC dan aplikasi pengguna di luar workspace | `./scripts/package-test.sh` |

[Panduan integrasi dan pengujian](docs/panduan-rtc.md) mencakup [uji Chromium](docs/panduan-rtc.md#menjalankan-sesi-ipv4), [negosiasi SDP](docs/panduan-rtc.md#membaca-jawaban-sdp), [DataChannel](docs/panduan-rtc.md#mengirim-teks-dan-biner), H.264, H.265, Opus, dan [statistik sesi](docs/panduan-rtc.md#membaca-statistik-sesi). Lihat juga [contoh program Blood](tools/probes/probe.blood), [cakupan pengembangan](docs/scope/index.md), [spesifikasi](docs/specs/), dan [riwayat perubahan](CHANGELOG.md).

## Lisensi dan atribusi

Mesin WebRTC Streamly RTC ditulis ulang dalam Blood berdasarkan [TailRTC](tailrtc/README.md), bagian dari [TailRemote karya Lewis Orton](https://github.com/LewisOrton/tailremote). Direktori [tailrtc/](tailrtc/) menyimpan kode C acuan dari [commit `1ee59df1`](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc).

Lihat [GNU AGPL-3.0](LICENSE) dan [pemberitahuan lisensi pihak ketiga](THIRD_PARTY_LICENSES.md).
