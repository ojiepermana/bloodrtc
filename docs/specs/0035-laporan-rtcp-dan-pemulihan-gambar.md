# 0035. Laporan RTCP dan pemulihan gambar

Beta · [Scope](../scope/0035-laporan-rtcp-dan-pemulihan-gambar.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Receiver Blood melaporkan penerimaan video H.264 pada satu sesi IPv4 dan meminta gambar utuh saat referensi hilang. Viewer macOS membuktikan hasil lewat piksel.

## Context

Pengirim sudah mengirim SR dan menangani RR serta PLI. Uji dua proses sebelumnya menyusun RR sendiri. Host desktop memaksa IDR sehingga gambar berikutnya saja tidak membuktikan respons PLI.

## Requirements

* AC-1. Baca RR produksi di sisi pengirim setelah verifikasi SRTCP. Cocokkan kedua SSRC, proporsi kehilangan per interval, total hilang bertanda, urutan tertinggi diperluas, jitter 90 kHz, LSR dan DLSR dengan angka acuan. Uji putaran, celah, paket terlambat, duplikat, beberapa interval serta sebelum dan sesudah SR.
* AC-2. Buktikan isolasi sesi dan sumber. SR asing, paket rusak, autentikasi gagal dan replay tidak boleh mengubah acuan. Periksa setiap anggota compound. Tutup dan buka sesi baru.
* AC-3. Sepakati hanya nack pli untuk H.264 PT 96 sebagai tambahan. Jangan minta IDR saat celah masih dapat dipulihkan. Uji kerusakan, tenggat, pembatasan ulang, pemulihan, PLI tanpa kesepakatan dan target lain.
* AC-4. Pada Host dan Viewer macOS, putuskan rantai gambar secara terkendali. Tahan IDR pilihan sampai Host mencatat PLI dan menerima RequestKeyframe. Buktikan satu koneksi, balasan input dan piksel pilihan melalui VideoToolbox dan Metal.
* AC-5. Jalankan blood check, blood test tanpa cache, sesi, video termasuk Main 10, penerima dua proses, paket, input, Viewer, desktop dan Chromium IPv4 termasuk Host. Pertahankan perilaku pengirim dan API lama.

## Decision

Simpan keadaan per sesi dalam RTC. Hitung RTP setelah pemeriksaan SRTP dan sumber, sebelum pengurutan 0034. Gunakan selisih modular untuk urutan dan waktu RTP, jam monoton untuk kedatangan dan jeda SR. Perbarui jitter dengan bobot 1/16. Gunakan 16 bit terbawah bagian detik dan 16 bit teratas pecahan NTP untuk LSR, satuan 1/65536 detik untuk DLSR. Keduanya nol sebelum SR yang cocok.

Kirim RR melalui jalur poll terlindungi setelah RTP pertama lalu berkala setiap 500 ms selama media aktif. Majukan acuan interval hanya sesudah berhasil. PLI menargetkan SSRC video yang disepakati. Setelah kehilangan pasti, ulangi saat masih perlu paling cepat setiap 500 ms dan hentikan pada IDR utuh yang lebih baru. Jangan biarkan gambar lama membatalkan pemulihan. Pertahankan semantik pengambilan frame 0034. Gunakan satu pemilik I/O, peer terpilih dan persetujuan aktif.

Pelapor memakai SSRC lokal sesi dan blok menunjuk SSRC video jawaban. Batasi total hilang pada rentang bertanda 24 bit. Bulatkan fraksi ke bawah dalam satuan 1/256, nol jika tidak ada kehilangan positif atau paket yang diharapkan. Lewati RR periodik tanpa RTP baru. PLI tetap dapat dikirim saat media berhenti. Gunakan SDES CNAME pada compound. Tolak jawaban kanonis yang menghapus PLI. Periksa juga gerbang PLI pada sesi tanpa kesepakatan.

Rusak, kedaluwarsa rakitan atau antrean paket dan kelebihan kapasitas memicu pemulihan. Penggantian dan kedaluwarsa hasil lengkap akibat konsumsi lambat tidak memicunya. Catat transisi sesuai urutan perakitan.

## Options considered

RR buatan skrip melewati jalur produksi. PLI pada setiap celah meminta IDR meski pengurutan dapat memperbaiki gambar. Uji respons khusus pada mode video acuan menjaga alur desktop biasa.

## Build plan

1. Hubungkan pengukuran dan laporan pada sesi Blood nyata. Uji angka acuan serta penolakan kontrol (AC-1 dan AC-2).
2. Hubungkan negosiasi dan kehilangan definitif dengan PLI. Jalankan pemulihan hingga piksel (AC-3 dan AC-4).
3. Verifikasi regresi, ulas seluruh diff dan ulangi tes pada sumber akhir (AC-5).

## Consequences

Perbarui kedua aplikasi bersama karena SDP pasangan Blood bersifat kanonis. Tanpa NACK mandiri atau RTX. Tidak ada dependensi baru. Untuk kembali, balikkan commit 0035 dan uji pasangan 0034.

## References

[RFC 3550 bagian 6.4](https://www.rfc-editor.org/rfc/rfc3550.html#section-6.4) dan [RFC 4585 bagian 6.3.1](https://www.rfc-editor.org/rfc/rfc4585.html#section-6.3.1).

* [x] Accepted setelah verifikasi macOS
