# 0036. Pemulihan paket NACK dan RTX

Beta · [Scope](../scope/0036-pemulihan-paket-nack-dan-rtx.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Viewer macOS meminta fragmen H.264 yang hilang agar gambar dapat selesai sebelum batas 500 ms. Host memakai riwayat pengirim yang sudah ada.

## Context

Antrean 0034 menahan sampai 64 nomor urut. PLI dari 0035 dapat meminta gambar utuh setelah kehilangan pasti. Saat ini penerima hanya mengenali satu SSRC video. Paket RTX membawa sumber dan nomor urut sendiri.

## Requirements

* AC-1. Tawarkan H.264 PT 96, Generic NACK, PLI dan RTX PT 97 dengan apt=96. Terima jawaban kanonis dengan pasangan FID berbeda dan bukan nol, atau profil 0035 tanpa RTX. Tolak pemetaan parsial atau salah secara atomik.
* AC-2. Pada loopback IPv4, tahan satu fragmen terenkripsi dari gambar yang dikirim lewat API video. Buktikan NACK SRTCP sampai ke pengirim, RTX dari riwayat dan satu frame identik sebelum tenggat. Cocokkan kedua SSRC, PT, nomor asli, timestamp dan marker.
* AC-3. Uji kedua urutan kedatangan asli dan RTX, putaran urutan, beberapa celah, duplikat, replay, autentikasi gagal, sumber, PT dan nomor asli yang salah. Satu celah terhitung sekali. Pertahankan RR untuk RTP asli dan batasi umpan balik menurut peran.
* AC-4. Uji tanpa RTX, riwayat tak tersedia, kiriman tertunda dan perbaikan kedaluwarsa. Hentikan permintaan yang tidak berguna. Tunjukkan kehilangan awal dan sisa serta kemajuan ke IDR berikut pada sesi sama.
* AC-5. Jalankan blood check dan blood test tanpa cache, transport native, sesi, video termasuk Main 10, paket, penerima dua proses, input, Viewer, desktop dan Chromium IPv4 termasuk Host. Pertahankan perilaku pengirim.

## Decision

Pertahankan satu pemilik I/O dan gunakan poll untuk mengirim Generic NACK berisi PID dan BLP melalui compound RR dan SDES. Batasi satu permintaan berhasil per celah dalam jendela aktif. Pengiriman tertunda tidak menghabiskan kesempatan. Jangan memperpanjang batas tunggu. PLI tetap mengikuti kehilangan definitif.

Terima SRTP hanya dari peer terpilih dengan persetujuan aktif dan sumber yang dinegosiasikan. Pisahkan replay RTP dari RTCP. Setelah verifikasi, ambil dua byte nomor asli dari payload RTX dan masukkan isi sisanya ke jalur perakitan yang sama hanya bila celah yang diminta masih hidup. Periksa kecocokan waktu gambar sejauh diketahui. Abaikan salinan yang kalah tanpa memengaruhi hasil atau hitungan perbaikan.

Catat per sesi jumlah nomor hilang saat celah teramati, jumlah yang diisi RTX dan jumlah yang tetap hilang saat ditinggalkan. Sajikan melalui statistik video penerima. Paket asli yang menyusul tepat waktu menutup celah tanpa menambah hitungan RTX. Batasi memori sesuai antrean. Jangan mengalokasikan daftar sebesar lompatan urutan.

## Options considered

PLI saja membuang kesempatan memperbaiki satu fragmen. Antrean RTX kedua memerlukan dua keputusan tenggat dan deduplikasi. Satu antrean menjaga urutan gambar ketika dua salinan tiba.

## Build plan

1. Hubungkan negosiasi, transport dan satu pemulihan nyata (AC-1, AC-2).
2. Uji perlombaan, batas waktu, isolasi dan jalur IDR (AC-3, AC-4).
3. Verifikasi pada macOS, ulas seluruh diff secara independen dan ulangi tes (AC-5).

## Consequences

Permintaan tunggal membatasi beban. Jika permintaan atau RTX hilang, penerima tetap memakai PLI. Tidak ada penyimpanan persisten atau dependensi baru. Untuk kembali, balikkan commit 0036 dan uji ulang pasangan 0035.

* [x] Accepted setelah verifikasi dan tes macOS
