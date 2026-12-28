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
