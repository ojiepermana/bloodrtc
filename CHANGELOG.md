# Changelog

Catatan perubahan Streamly mengikuti format [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed

- Viewer kini bernama Streamly, Host menjadi Streamly Host, dan Gateway menjadi Streamly Gate. Repositori pindah ke [ojiepermana/streamly](https://github.com/ojiepermana/streamly).
- Paket Blood bernama `streamlyrtc`, `streamlyhost`, `streamlyviewer`, `streamlygate`, dan `streamlygateweb`. Gunakan awalan `STREAMLY_` untuk variabel build dan pengujian.
- ID bundle, penyimpanan, layanan Bonjour, header HTTP, dan tanda tangan penemuan perangkat berubah. [Perbarui semua komponen bersama](README.md#memperbarui-instalasi-lama).
- Biner Linux dan layanan systemd kini bernama `streamly-gate` dan `streamly-gate.service`. Ikuti [petunjuk pemasangan](apps/gateway/README.md#memasang-sebagai-service-systemd) sebelum menjalankan installer.

### Added

- [Uji pemisahan pada macOS](docs/specs/0039-uji-pemisahan-rtc-host-dan-viewer.md) membangun Host dan Viewer dari repo terpisah dengan revisi RTC terkunci. Kedua aplikasi memeriksa video dan pilihan lewat IPv4. Pesan kesalahan membedakan format signaling dan pilihan yang tidak cocok.

- [Pengukuran Receiver Blood di macOS](docs/specs/0037-statistik-dan-pengukuran-receiver-blood.md) menghubungkan statistik Host dan Viewer. Laporan memisahkan waktu tunggu balasan dari waktu hingga perubahan terlihat di jendela Viewer.

- [Pemulihan paket di macOS](docs/specs/0036-pemulihan-paket-nack-dan-rtx.md) memungkinkan Receiver Blood meminta paket H.264 yang hilang lewat NACK. Jika kedua sisi menyepakati RTX, pengirim dapat memperbaiki gambar dari riwayatnya sebelum tenggat.

- [Receiver Blood di macOS](docs/specs/0035-laporan-rtcp-dan-pemulihan-gambar.md) mengirim Receiver Report melalui SRTCP dan meminta keyframe saat kehilangan gambar. Perbarui Host dan Viewer bersama karena profil SDP pasangan Blood kini mensyaratkan PLI.

- [Receiver](packages/rtc/README.md) menunggu hingga 500 ms untuk melengkapi gambar H.264 ketika paket datang tidak berurutan. Aplikasi dapat memeriksa jumlah gambar yang dibuang karena kedaluwarsa, kapasitas penuh atau penggantian oleh gambar baru.

- Di macOS, mode `--desktop` mengirim video H.264 dari satu jendela uji Host. Saat Anda memilih 17 atau 42 di [Viewer](apps/desktop/viewer/README.md), angka di jendela Host berubah dan terlihat kembali melalui video. Kedua aplikasi berjalan tanpa Python.

- Receiver menyediakan frame H.264 Annex B milik aplikasi melalui `take_receiver_frame` setelah setiap poll. [Contoh macOS](apps/desktop/viewer/README.md) memeriksa gambar awal dan gambar lanjutan sesuai pilihan Viewer dalam satu sesi IPv4.

- Viewer macOS meminta kanal `input` melalui `open_receiver_input`, lalu mengirim pesan biner dengan `send_receiver_binary`. [Uji dua aplikasi](tests/e2e/input-macos.sh) memeriksa pilihan dan konfirmasi Host lewat kanal itu.

- Receiver membuka koneksi IPv4 ke pengirim Blood melalui `start_receiver`. Jalankan `poll_receiver` secara berkala untuk memproses nominasi ICE, verifikasi sertifikat dan pembaruan persetujuan. Lihat [panduan Receiver](packages/rtc/README.md#koneksi-receiver-ipv4).

- `Producer` memungkinkan beberapa tugas mengirim media dan pesan, mengubah batas bitrate dan membaca statistik sambil pemilik menjalankan I/O.

- `renegotiate` memperbarui Opus, arah video dan batas pesan pada sesi aktif tanpa membuka koneksi kedua.

* Aplikasi dapat membatasi alamat peer ke rentang Tailscale dengan `Config.tailscale_only` atau `set_tailscale_only` sebelum negosiasi. Filter tetap berlaku saat peer berpindah alamat.
* Aplikasi dapat mengantrekan paket Opus lewat `send_audio` setelah sesi terhubung dan audio disepakati.
* Statistik sesi menampilkan jumlah upaya pengiriman Sender Report dan jumlah datagram sah yang memuat Receiver Report.

### Changed

* Selama menunggu izin balik ICE, sesi dapat menjawab pengulangan pesan terakhir DTLS tanpa membuka kanal data lebih awal.
* Sesi menerbitkan `Connected` setelah izin ICE aktif, sertifikat peer cocok dengan sidik SDP dan kedua arah proteksi siap. Lihat [panduan integrasi](docs/panduan-rtc.md#mengaktifkan-transport-terlindungi).
* Sesi mengirim laporan terlindungi untuk tiap sumber video dan audio. Laporan kontrol yang rusak, berulang, terlalu lama atau berasal dari alamat yang belum berhak tidak menambah statistik penerimaan ([0005](docs/specs/0005-identitas-peer-dan-proteksi-transport.md)).
