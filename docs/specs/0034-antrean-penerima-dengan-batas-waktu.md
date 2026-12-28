# 0034. Antrean penerima dengan batas waktu

Beta · [Scope](../scope/0034-antrean-penerima-dengan-batas-waktu.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Viewer macOS dapat menunggu paket yang terlambat tanpa menghentikan kanal input. Aplikasi dapat melihat gambar yang menunggu dan alasan pembuangan.

## Context

Pada 0031 satu celah langsung menggugurkan gambar. Viewer desktop 0033 membandingkan waktu RTP secara numerik dan dapat menyimpan gambar lama di kanal ketika decoder sibuk.

## Requirements

* AC-1. Bandingkan byte Annex B, waktu dan jenis gambar dari sesi SRTP IPv4 terurut dan urutan yang dipulihkan. Uji fragmen tengah terlambat, duplikat, putaran nomor dan waktu, marker mendahului isi dan pergantian gambar.
* AC-2. Amati antrean dan penghitung per alasan dari API Receiver. Uji sebelum dan tepat pada tenggat, polling atau pembacaan tanpa paket baru, duplikat dan ekor setelah batas. Gambar yang sama tidak boleh terbit atau dihitung lagi.
* AC-3. Paksa batas paket, byte dan gambar. Buktikan pemulihan, penggantian hasil dan penutupan saat pemanggil masih memegang frame. Periksa sesi baru.
* AC-4. Bandingkan desktop normal dengan konsumsi decoder ditahan lebih dari 500 ms saat pilihan dikirim. Buktikan tanda terima saat tertahan dan piksel pilihan sesudahnya pada WebRTC nyata.
* AC-5. Jalankan blood check, blood test, regresi Viewer dan pengirim Chromium IPv4 termasuk Host. Pertahankan SDP, API lama dan perilaku pengirim.

## Options considered

Menunggu semua frame dalam FIFO menambah umur gambar saat decoder lambat. Langsung melewati celah menghilangkan gambar yang masih bisa diperbaiki.

## Decision

Urutkan paket setelah autentikasi di RTC. Pertahankan perakit 0031 dan satu hasil lengkap terbaru. Gunakan pembacaan statistik terpisah agar pencocokan Event lama tetap berlaku.

## Feature design

Gunakan selisih modular maju di bawah setengah rentang u16 dan u32. Nol sah sebagai waktu pertama. Seperti 0031, awal aliran diasumsikan pada batas gambar. Simpan paling banyak 63 paket mendahului urutan berikutnya, maksimal 256 KiB payload dan empat timestamp tertunda. Satu rakitan maksimal 2048 paket dan 4 MiB termasuk awalan, satu hasil maksimal 4 MiB. Tolak luapan dengan aman dan lanjutkan pada batas gambar yang diketahui. Empat timestamp hanya menghitung paket tertunda, di luar rakitan aktif. Lewati ekor yang meragukan sampai marker yang pasti lalu terima gambar berurutan berikutnya. Uji juga marker hilang. Hanya satu alasan per gambar yang dibuang.

Gunakan jam monoton. Batas tunggu dan rakitan 500 ms sejak kedatangan pertama yang relevan, termasuk waktu dalam antrean. Hasil lengkap berlaku 500 ms sejak selesai. Kedatangan ulang tidak memperpanjang batas. Periksa saat paket masuk, poll dan pengambilan. Bedakan kedaluwarsa, kapasitas dan penggantian. Lepaskan penyimpanan saat tutup tanpa mengubah data yang sudah dipindahkan ke pemanggil.

Viewer tetap memproses pesan saat decoder sibuk dan menghindari penyerahan gambar basi. Ambil hasil desktop saat decoder siap. Buktikan urutan mulai, tanda terima, pelepasan dan waktu RTP gambar segar pertama sesudah jeda. Batasi mode penahanan pada uji otomatis. Jangan tambah RTCP, NACK, RTX, dependensi atau perubahan Host.

## Build plan

1. Uji satu sesi lokal dan hubungkan pengurutan serta statistik di RTC (AC-1 sampai AC-3).
2. Periksa penyerahan ke decoder dan jalankan sesi desktop pembanding (AC-4).
3. Verifikasi regresi, ulas seluruh perubahan dan ulangi pengujian pada macOS (AC-5).

## Consequences

Pemulihan bergantung pada batas replay transport dan paket yang masih tersedia. Gambar tanpa awal yang pasti bisa hilang. Untuk kembali, balikkan commit 0034 dan jalankan sesi desktop 0033.

* [x] Accepted setelah verifikasi macOS
