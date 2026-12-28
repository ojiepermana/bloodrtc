# 0031. Frame H.264 dari paket SRTP

Beta · [Scope](../scope/0031-frame-h264-dari-paket-srtp.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Viewer membaca gambar acuan terenkode yang berubah mengikuti pilihan melalui satu sesi IPv4 lokal di macOS.

## Context

0029 sudah memeriksa peer, persetujuan dan SRTP. 0030 membuka kanal input. Pengirim lama menandai paket terakhir setiap gambar. RTC tetap memiliki satu pemilik I/O dan aplikasi tetap memiliki protokol pilihan.

## Requirements

* AC-1. Hanya terima RTP terautentikasi dari jalur aktif dengan SSRC dan PT hasil negosiasi. Buang padding yang sah. Tolak padding rusak, sumber lain, tag salah dan replay.
* AC-2. Bandingkan byte SPS, PPS, IDR dan gambar lanjutan dengan acuan melalui pengirim lama. Uji NAL tunggal, STAP-A dan FU-A, waktu RTP dan penanda keyframe.
* AC-3. Uji celah, duplikat, urutan salah, pergantian waktu, paket cacat, batas kapasitas dan usia, pemulihan, penghitung berputar, pembacaan sekali dan penutupan.
* AC-4. Dalam dua proses Blood, periksa gambar awal, pilihan Viewer, balasan dan gambar yang sesuai pada sesi yang sama. Ulangi dengan pilihan berbeda dalam sesi baru. Hanya SDP melalui berkas.
* AC-5. Jalankan pemeriksaan dan tes Blood, tes sesi, receiver, paket, Host dan regresi browser pengirim pada macOS.

## Decision

Tambahkan ReceivedFrame dengan data milik konsumen dalam Vec<u8> Annex B (awalan empat byte per NAL), timestamp_90khz u32 dan keyframe dari NAL tipe 5. Aplikasi memanggil take_receiver_frame(mut r) setelah setiap poll_receiver termasuk saat tanpa event. Hasil Option berpindah sekali dan konsumen melepasnya setelah pemakaian melalui aturan kepemilikan Blood. Tutup membuang semua buffer internal.

## Feature design

Satu rakitan per sesi, maksimal 2048 paket dan 4 MiB termasuk awalan. Tenggat 500 ms dari paket pertama dengan jam monoton. Periksa saat polling atau pengambilan. Simpan satu hasil lengkap terbaru selama maksimal 500 ms sejak selesai. Buang hasil lama ketika diganti. Syarat terbit adalah marker, NAL gambar dan semua fragmen lengkap. Periksa panjang dan tipe setiap unit serta konsistensi FU. Gunakan urutan modular 16 bit. Abaikan paket lama. Pada celah atau kerusakan buang gambar terdampak beserta ekornya. Jangan satukan timestamp berbeda. Awal sesi mengasumsikan pengirim mulai pada batas gambar karena RTP tanpa penanda awal tidak membuktikan hilangnya prefiks pertama.

## Options considered

Menambah varian Event memaksa konsumen lama mengubah pencocokan. Pembacaan terpisah menjaga jalur pesan dan membatasi pemakaian memori.

## Build plan

1. Sambungkan perakit Blood ke jalur penerima dan uji batas serta sesi terlindungi (AC-1 sampai AC-3).
2. Perluas contoh input dengan gambar acuan H.264 yang sah dan perbandingan byte melalui API publik (AC-4).
3. Jalankan regresi, ulasan independen dan tes akhir (AC-5).

## Consequences

Belum ada dekode, tampilan, pengurutan ulang atau pemulihan lewat RTCP. Tidak ada migrasi. Balikkan commit 0031 dan ulangi regresi pengirim untuk kembali ke 0030.

* [x] Accepted setelah verifikasi macOS
