# Ulasan independen 0034 di main

Sol (gpt-6.2-sol) menulis kode dan tes. Peninjau Astra (gpt-6.3-astra high) bekerja dalam subagen terpisah dengan akses baca saja. Model dan tingkat penalaran diperiksa dari metadata Codex.

## Putaran pertama

**Perubahan diminta.** Peninjau memeriksa 13 berkas dari `9f2137c` sampai pohon indeks `90081aa3a232284a9b8c60a757c647fe3f1e5c91`. Tidak ada perubahan di luar indeks. Pemeriksaan whitespace dan sintaks skrip lulus.

* Mayor, `packages/rtc/receiver_video.blood:253`. Paket 1 pada waktu RTP 11 mulai pada 10 ms dan kedaluwarsa pada 510 ms. Marker paket 3 pada 511 ms bisa membuka kembali antrean selama 500 ms. Gambar berikutnya pada paket 4 tertahan.
* Mayor, `packages/rtc/receiver_video.blood:208`. Setelah paket 1, paket 3 tanpa marker menunggu sejak 10 ms. Paket 4 dengan waktu RTP lain dan marker tiba pada 400 ms. Saat 510 ms, alasan paket 4 harus menunjukkan gambar terputus. Umurnya baru 110 ms.
* Minor, `packages/rtc/receiver_video_tests.blood:119,154,177`. Periksa juga alasan dan hitungan untuk NAL rusak, 2049 paket dan satu byte di atas 4 MiB.

## Putaran kedua

**Perubahan diminta.** Subagen Astra baru meninjau 14 berkas sampai `180b087e11a1e78ed45a3557de5143f680ca94e7`. Ketiga kasus pertama sudah ditangani. Tidak ada perubahan pengirim atau berkas di luar indeks.

* Mayor, `packages/rtc/receiver_video.blood:202–204,235–239`. Paket 1 dan 3 tanpa marker memiliki waktu RTP 10 dan tiba pada 10 dan 20 ms. Paket 4 bertanda waktu 20 dengan marker tiba pada 30 ms. Saat polling pada 530 ms, pelepasan rakitan aktif bisa mencatat gambar kedua sebagai terputus walaupun usianya mencapai 500 ms. Kedua gambar seharusnya dihitung kedaluwarsa.

## Putaran ketiga

**Perubahan diminta.** Peninjau Astra baru memeriksa seluruh 14 berkas sampai `89b462233bc6e2a222a836555c4f9937aa926336`. Semua temuan sebelumnya sudah ditangani.

* Mayor, `packages/rtc/receiver_video.blood:233–234`. Tiga fragmen FU berurutan dengan waktu 10, 9 dan 10 dapat menghasilkan IDR yang kehilangan bagian tengah. Rakitan aktif harus gugur saat paket dengan nomor urut baru membawa waktu mundur atau tepat setengah rentang.
* Minor, `packages/rtc/receiver.blood:154–156`. Periksa kedaluwarsa melalui pembacaan statistik saja tanpa poll atau pengambilan lebih dahulu.

## Putaran keempat

**Disetujui dengan satu catatan ringan.** Peninjau Astra baru memeriksa 14 berkas dari `9f2137c` sampai `2691b0adfe4de85567478891fc212c9f6f18abe8`. Semua temuan sebelumnya memiliki tes regresi dan dinyatakan selesai. Pengirim dan SDP tetap utuh. Pemeriksaan whitespace dan sintaks skrip lulus.

Catatan ringan di `packages/rtc/receiver_video_tests.blood:458` menyarankan pemeriksaan tambahan bila waktu RTP kelima yang memicu luapan mendahului isi antrean. Kasus tersebut masuk pemeriksaan terpisah pada [tes akhir](test-report.md).
