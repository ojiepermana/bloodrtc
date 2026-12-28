# Host macOS

Program Blood untuk satu sesi IPv4 loopback. Dari akar workspace, sediakan Blood 0.0.23 dan [alat native RTC](../../packages/rtc/README.md). Untuk uji browser siapkan juga Node, npm dan uv.

```sh
./scripts/prepare-rtc.sh
blood build rtchost.main -o ./rtchost
./scripts/prepare-rtc.sh --browser
node scripts/browser-ipv4.mjs --host
```

Driver uji mengirim satu baris JSON berisi alamat, tawaran SDP dan dua gambar acuan melalui pipa. Host menjawab SDP melalui pipa yang sama. Chromium menerima H.264 merah dan biru lewat WebRTC dan menguji format pesan v1 dengan mengirim `ping:17` pada kanal `input` dan menunggu `pong:17`. Driver menguji port setelah penutupan dan mengirim konfirmasi sebelum Host keluar. Tidak ada tangkapan desktop atau aksi input sistem.

[AGPL-3.0](LICENSE). Host memakai API bloodrtc 0.1.0 dan [penyedia native RTC](../../packages/rtc/README.md#lisensi).

## Satu pilihan dari Viewer

Jalankan `./tests/e2e/input-macos.sh` dari akar workspace setelah penyiapan native. Mode `./rtchost --input DIREKTORI` menunggu tawaran [Viewer](../viewer-macos/README.md) dalam direktori kosong privat yang sama selama paling lama sepuluh detik. Host mengembalikan tawaran yang diterima beserta jawaban SDP. Host hanya menerima satu kanal bernama `input`. Setelah menerima tiga byte `[1, 1, n]` dengan `n` dari 1 sampai 255, Host menerapkan pilihan lokal dan membalas `[1, 2, n]` lewat RTC. Nomor 17 dan 42 menjadi contoh format aplikasi v1.

Saat terhubung, Host mengirim SPS, PPS dan gambar IDR merah 64 × 64. Ketika pilihan masuk, Host mengirim gambar P yang mengacu pada IDR itu. Nomor ganjil menghasilkan biru dan nomor genap menghasilkan hijau. Contoh memakai `mtu: 60` agar ketiga bentuk paket H.264 muncul dalam satu sesi. Semua gambar acuan tertanam di program.
