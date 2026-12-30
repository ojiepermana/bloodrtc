# Uji desktop 1080p60 di satu Mac

Gunakan sesi grafis lokal macOS arm64 pada 60 Hz, dengan ruang untuk konten 1920 × 1080 piksel. Siapkan kedua aplikasi sesuai [petunjuk Viewer](../../../apps/desktop/viewer/README.md). Pertahankan skala dan beban mesin selama pengukuran. Dari akar repo jalankan

```sh
(cd tests/e2e/bench && blood check && BLOOD_NO_VERDICT_CACHE=1 blood test)
tests/e2e/bench-macos.sh single
tests/e2e/bench-macos.sh > /tmp/desktop.jsonl
```

Tanpa argumen, skrip menjalankan tiga sesi utama dan satu kontrol. Gunakan `control` untuk mengulang kontrol saja. Setiap baris JSON merangkum satu sesi termasuk kegagalan. Exit 1 berarti ada sesi gagal. Nama revisi dengan akhiran `+dirty` menandakan perubahan lokal. Simpan identitas diff bersama hasil. Nomor sesi acak membedakan pengulangan. Seed 1 memilih urutan tetap 17 lalu 42 secara bergantian. Pakai hasil hanya untuk loopback IPv4, pada metode, mesin, beban dan seed yang sama.

Host dan Viewer bertukar SDP sementara. Video H.264 dan 18 pilihan sintetis melewati RTC. Alat Blood memasangkan rekaman sesudah kedua proses selesai. Ia mencocokkan waktu RTP dan penanda piksel. Kontrol menonaktifkan pengamat jendela Viewer. Skrip memeriksa dependensi dengan otool, mengambil sampel proses setelah satu detik dan mencoba mengikat ulang kedua port setelah penutupan. Hasil tidak memuat gambar, SDP atau input pribadi.

## Menafsirkan satu sesi

* `source`, `capture`, `gpu` dan `window` menghitung penanda unik. Pemanasan mencakup 1 sampai 180, bagian stabil 181 sampai 1020 dan ekor 1021 sampai 1080. Pengamatan berulang atas gambar yang ditahan masuk `repeats`. `missing_stable` mencantumkan nomor yang hilang. Satu rangkaian 840 sampel berjarak 839 interval. Batas rentang waktu dari sampel pertama ke terakhir adalah 13,966667 sampai 14 detik, dengan toleransi satu interval dari 839/60 detik.
* Durasi dalam ns memakai CLOCK_MONOTONIC pada satu Mac. Median dan P95 memakai peringkat 50% dan 95% dibulatkan ke atas. Nilai kosong menghasilkan null. Metrik video dan durasi perintah Metal memakai rentang stabil. Waktu callback selesai GPU adalah batas atas. Durasi perintah memakai selisih waktu mulai dan akhir GPU. Pengamat jendela mengukur kapan piksel teramati oleh ScreenCaptureKit. Waktu penyalaan panel tidak diukur.
* `rtt_ns` berakhir saat balasan cocok. `visual_ns` berakhir pada perubahan pilihan pertama di jendela atau pada penyelesaian GPU untuk kontrol. Keduanya memakai seluruh 18 pilihan. Jarak perintah diperiksa terhadap satu detik dengan toleransi 50 ms.
* CPU Host dan Viewer memakai jumlah waktu user dan sys dari time dibagi waktu nyata proses, dalam persen satu inti. `video_bps` memakai delapan kali penghitung byte video RTC termasuk RTX dibagi masa hidup Host dalam detik, termasuk persiapan dan penutupan. GPU sistem memakai Device Utilization dari AGXAccelerator, lima sampel latar sebelum sesi lalu sekitar dua sampel per detik selama kedua proses berjalan. Angka itu juga mencakup aplikasi lain.

Dalam mode ini saja, Host dan Viewer menggunakan NSActivityLatencyCritical dan menjadwalkan presentasi Metal pada waktu target CADisplayLink. Aktivitas berakhir saat penutupan. Ini dapat meningkatkan konsumsi daya. Gunakan layar 60 Hz dan laporkan beban latar bersama hasil. Penjadwalan tidak menjamin setiap sesi memenuhi batas waktu.
