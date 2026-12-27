# Verifikasi 0014 · Jam media dan jeda pemutaran

Astra 6.3 high mengimplementasikan tugas clock pada jalur sesi IPv4. Astra 6.3 medium menulis tes baru dan memeriksa perubahan terintegrasi di `53d826cf3da4e403873165ccce293f3892a32c7c`. Metadata sesi mengonfirmasi kedua model. [Rancangan](../../specs/0014-jam-media-dan-jeda-pemutaran.md) tetap sama. Sesi mengunci acuan saat antrean menerima media pertama. Percobaan yang ditolak tidak mengunci acuan.

## Pengamatan di penerima

Perintah `scripts/video-test.sh --main10` menjalankan dua sesi lewat UDP IPv4 lokal untuk setiap pasangan pengirim dan penerima. Adaptor mengatur jam dalam salinan sementara dan penerima memeriksa paket sesudah membuka SRTP dan SRTCP. Hasilnya `executed=16 passed=16 failed=0 skipped=0` dan Main 10 128×96 dengan Y=513. [Skenario penerima](../../../scripts/video-test.sh) memeriksa hasil berikut.

| Kriteria | Nilai yang diharapkan dan diterima |
| --- | --- |
| AC-1 | Pada 1,017 detik, SR video dan audio memuat 91.530 dan 48.816. Acuan 0 dan 999.999 ns sama-sama menghasilkan 90 dan 48 pada 1 ms. Di luar tahap pengaturan, hasilnya WrongState. |
| AC-2 | Tanpa acuan, setelah 100 ms pengirim melaporkan 99.000 dan 52.800. Saat kalender maju 10 detik, RTP tetap dan detik NTP bertambah 10 dengan pecahan 0x80000000. |
| AC-3 | ID 5 menghasilkan byte 52 00 00 23 dalam heksadesimal saat audio berumur 2.000 ms dan RTT 16 ms. Tanpa ID, header tetap 12 byte. RTT 10 ms, antrean 40 ms dan kehilangan 2 persen menghasilkan maksimum 13 unit. |
| AC-4 | Batas audio menjadi nol pada 2.001 ms. Setelah tekanan mereda, batas masih 10 unit pada 2.999 ms dan turun ke 2 pada 3.001 ms. |

## Regresi

`blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, penerima, lima tes C transport, pembanding C SDP dan `git diff --check` semuanya keluar 0. Seluruh 112 tes Blood dieksekusi. [Tes jam](../../../media_clock_tests.blood) juga mencakup acuan masa depan, pembungkusan RTP, ambang RTT, PLI, FIR dan NACK. Lint memberi saran lama tentang ukuran VideoFrame. Pengujian menilai petunjuk pada paket. Browser menentukan waktu tampil sebenarnya.

## Verifikasi setelah ulasan

[BUG-001](bugs/BUG-001.md) menambahkan satu regresi untuk pembaruan ICE dalam milidetik yang sama. Sesudah perbaikan, perintah di atas lulus lagi dengan 113 dari 113 tes Blood tanpa cache, 16 tes penerima termasuk Main 10, lima tes transport dan pembanding SDP. Seluruh kriteria tetap terpenuhi.
