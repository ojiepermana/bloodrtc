# 0037. Statistik dan pengukuran Receiver Blood

Beta · [Scope](../scope/0037-statistik-dan-pengukuran-receiver-blood.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Tujuan dan batas

Ikuti satu pilihan dan satu gambar pada jalur desktop 0033 di satu Mac arm64, IPv4 loopback. Pertahankan format input, RTP dan perilaku pengirim. Pengujian beban 1080p60, CPU, GPU sistem dan tiga sesi stabil termasuk 0038.

## Keputusan dan penerimaan

1. **AC-1.** Perluas statistik video penerima dalam streamlyrtc tanpa UI. Bedakan gambar diterima, lengkap, diambil dan dibuang menurut alasan. Pisahkan kehilangan paket dan RTX. Buktikan duplikat tidak menggandakan hitungan, penggantian dan kedaluwarsa terlihat, serta batas sesi terjaga.
2. **AC-2.** Aktifkan pencatatan hanya untuk pengukuran. Pasangkan nomor tangkapan dan waktu monoton saat sampel ScreenCaptureKit diterima dengan data encoder yang sesuai. Catat pengajuan video dan statistik pengirim sebelum tutup. Cocokkan sesi dan waktu RTP 90 kHz yang diperpanjang melintasi putaran. Uji putaran dan kehilangan. Urutan keluaran dekoder saja tidak cukup karena gambar bisa diganti.
3. **AC-3.** Hubungkan pengiriman pilihan, penerapan, balasan tervalidasi dan perubahan piksel dengan ID sintetis. Ukur RTT dan respons visual terpisah. Bedakan dekode, batas selesai GPU yang dibuktikan sinkronisasi dan pengamatan piksel jendela Viewer secara independen. Laporkan batas ketelitian. Pengamatan jendela tidak membuktikan waktu panel fisik. Uji gambar terlambat dan kasus gagal.
4. **AC-4.** Alat Blood menggabungkan dua proses sesudah sesi tanpa Python. Catat revisi, mesin, metode, beban, seed dan sesi. Tolak perbandingan bila metode, beban atau seed hilang atau berbeda. Tampilkan hitungan, sampel tidak berpasangan dan alasan gagal termasuk akhir aliran Host setelah Viewer keluar. Gunakan waktu monoton satu Mac dengan satuan eksplisit. Jangan simpan SDP, gambar, isi input atau log mentah pada hasil. Hanya signaling sementara boleh masuk direktori sesi.
5. **AC-5.** Jalankan pengukuran nyata, blood check, blood test tanpa cache dan regresi macOS [0036](../scope/0036-pemulihan-paket-nack-dan-rtx/test-report.md). Ulas seluruh perubahan dan uji lagi sesudah perbaikan.

## Urutan dan pemulihan

Mulai dari satu sesi desktop sampai laporan, lalu perluas tes batas dan kegagalan. Telemetri lokal terpisah menjaga protokol dan jalur biasa. Menambah penanda protokol akan mengikat dua rilis aplikasi. Nonaktifkan pengukuran atau balikkan commit 0037 lalu uji pasangan 0036.

* [x] Accepted setelah verifikasi dan tes macOS
