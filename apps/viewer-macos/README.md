# Viewer macOS

Viewer Blood mengirim satu pilihan melalui kanal `input` yang andal dan berurutan. Contoh ini memakai IPv4 loopback pada satu Mac. Nomor pilihan harus 1 sampai 255. Versi aplikasi v1 memakai tiga byte `[1, 1, n]` untuk pilihan dan `[1, 2, n]` untuk konfirmasi. Viewer hanya menerima konfirmasi dengan nomor yang dikirim.

Dari akar workspace, sediakan Blood 0.0.23 dan [dependensi native](../../packages/rtc/README.md). Skrip membangun dua program dan mencocokkan pilihan 17 lalu 42 dalam dua sesi.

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

[AGPL-3.0](LICENSE). Viewer memakai API bloodrtc 0.1.0 dan [penyedia native RTC](../../packages/rtc/README.md#lisensi).
