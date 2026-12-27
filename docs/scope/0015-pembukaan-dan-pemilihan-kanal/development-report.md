# Verifikasi 0015 · Pembukaan dan pemilihan kanal

Tugas channel di rtc, main. [Developer](resume-report.md) menghubungkan usrsctp dengan [status sesi](../../../session.blood) dan [pemilihan kanal](../../../datachannel.blood). Pemimpin menguji aplikasi dan menulis skenario regresi. Satu sesi menjaga satu asosiasi. Tidak ada API pemilihan ID oleh aplikasi.

| Kriteria | Bukti runtime |
| --- | --- |
| AC-1 | Dua sesi Blood di loopback mencapai status SCTP tanpa kanal balasan setelah penerima membuang INIT_ACK dan COOKIE_ACK pertama. Tes C dengan jam terkendali mengamati pengulangan INIT pada selang 200, 400, 800 dan 1.000 ms. Port bawaan 5.000 dan 65.535 diterima. Nilai nol dan 65.536 ditolak. |
| AC-2 | Tes C menolak CRC, port, tag, bagian terpotong serta cookie rusak, milik sesi lain, dari masa depan atau berumur 60.001 ms. Cookie 60.000 ms berhasil. Tes Blood menolak jenis, parameter, arah, panjang dan UTF-8 yang salah. Label 145 byte diterima utuh sekali. Saat ACK tertahan, tidak ada callback atau tujuan. Sesudah ruang tersedia, satu callback membawa label awal. |
| AC-3 | Chromium membuka mouse, control, input dan chat pada kedua peran DTLS. Dari enam pesan masuk, gerakan pertama dan pesan setelah reset menemui NotReady saat aplikasi mencoba membalas. Urutan empat balasan di browser adalah control, input, input dan again. Kanal terakhir memakai ulang ID input setelah reset. Urutan input lebih dahulu diuji dengan dua sesi Blood. |
| AC-4 | Penerima mengirim ABORT dan SHUTDOWN dengan tag salah, lalu tag sah. Hanya tag sah mematikan kedua status data dan kiriman baru. Penerima membuka paket SRTP dan memeriksa isi H.264 sebelum dan sesudah setiap penutupan. Tes C juga memeriksa ABORT dengan tag pantulan. |

## Reproduksi

Dari akar paket setelah penyiapan dependensi lokal di [README](../../../README.md), jalankan rangkaian berikut.

```sh
blood check
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test
cc -std=c11 -Wall -Wextra -Werror -I.rtc-deps/include scripts/sctp_test.c -L.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test
.blood/sctp_test
scripts/video-test.sh --main10
scripts/session-test.sh
node scripts/browser-ipv4.mjs
```

Saat menyiapkan tes, pemeriksaan awal menunggu dua kolom statistik. Penerima uji semula mencoba membuka laporan kontrol sebagai video dan mengirim handle kosong saat membersihkan pengamat. Pemimpin memisahkan PT 96 dan memakai fungsi pelepasan pengamat khusus. Hanya paket yang lolos autentikasi dan pemeriksaan isi dihitung.

Verifikasi lulus untuk AC-1 sampai AC-4. Pemeriksaan, lint, 116 tes Blood, 18 tes penerima termasuk Main 10, delapan tes siklus sesi dan tes SCTP native selesai dengan kode 0. Lint mempertahankan saran lama tentang ukuran VideoFrame. Dua skenario khusus kanal pada Chromium 161.0.8219.4 lulus dengan kode 0 dalam proses terpisah yang hanya menjalankan channels dan activeChannels dari skrip di atas. Keduanya mendekode dua gambar. Kembangkan, ketiga langkah dan Verifikasi dicentang. Pengujian independen masih menjadi syarat penutupan.
