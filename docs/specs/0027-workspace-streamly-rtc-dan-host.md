# 0027. Workspace Streamly RTC dan Host

Beta · [Scope](../scope/0027-workspace-streamly-rtc-dan-host.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Keputusan

Pisahkan paket sebelum menambahkan receiver. Pertahankan nama, versi 0.1.0, semua program publik dan perilaku pengirim. Workspace memuat hanya `packages/rtc` dan `apps/desktop/host`. Host bergantung langsung pada API publik Streamly RTC. Pustaka memiliki FFI, sumber C, izin simbol, dependensi lokal, pemberitahuan lisensi dan tes unit. Host memiliki loop sesi dan aturan pesan. Viewer, tangkapan layar dan perubahan protokol berada di luar tahap ini.

## Urutan dan penerimaan macOS

1. **AC-1** Catat hasil pengirim lama. Pindahkan paket lengkap dan siapkan penyedia native dari arsip terverifikasi dalam cache kosong milik paket. Jalankan check dan test di workspace serta pada salinan RTC tanpa induk. Bandingkan sumber pengirim dengan revisi awal.
2. **AC-2** Bangun Host dari checkout bersih. Gunakan tawaran Chromium pada loopback IPv4 dan dua IDR acuan dari FFmpeg melalui pipa lokal yang sama dengan uji pengirim. Host menjawab SDP tanpa mencatatnya, mengirim gambar merah Annex B lalu biru AVCC, serta membalas `ping:17` dengan `pong:17` pada kanal input (format uji v1). Periksa piksel, balasan dan penghentian. Kegagalan koneksi atau masukan tak sah harus berakhir dengan kesalahan dan melepaskan sesi.
3. **AC-3** Bangun dan jalankan konsumen eksternal hanya dengan paket yang dipisahkan dan dependensinya. Gunakan izin FFI eksplisit sesuai kebutuhan Blood. Tidak ada sumber, cache atau jalur absolut ke checkout asal yang diperlukan saat build.
4. **AC-4** Pertahankan perintah uji dari akar. Uji sesi, video dan Chromium dengan pengirim lama dan baru. Saat mengukur, pilih akar paket dari pohon Git tiap revisi. Bangun kedua tata letak dengan driver dan penyedia yang sama. Jalankan tes metadata dan jangan ubah bukti 0024 sampai 0026.

## Risiko dan pemulihan

Salah akar dapat menyertakan Host dalam pengukuran atau menyembunyikan ketergantungan pada berkas lokal. Uji di direktori sementara tanpa cache induk dan tolak revisi tanpa manifest. Jika migrasi mengubah perilaku, kembali ke 4e3d0c0 untuk seluruh tata letak dan siapkan ulang dependensi sebelum menyelidiki protokol.

* [x] Accepted setelah verifikasi macOS
