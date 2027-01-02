# Mengukur satu sesi desktop di satu Mac

Gunakan Mac arm64 dengan sesi grafis lokal dan persiapan yang tercantum di [Viewer](../../../apps/desktop/viewer/README.md). Dari akar workspace Anda bisa menjalankan

```sh
./tests/e2e/measure-macos.sh > /tmp/normal.json
./tests/e2e/measure-macos.sh > /tmp/ulang.json
./tests/e2e/measure-macos.sh compare /tmp/normal.json /tmp/ulang.json
./tests/e2e/measure-macos.sh hold > /tmp/tertahan.json
./tests/e2e/measure-macos.sh late-picture > /tmp/terlambat.json
./tests/e2e/measure-macos.sh wrong-ack > /tmp/balasan-salah.json
./tests/e2e/measure-macos.sh wrong-picture > /tmp/gambar-salah.json
./tests/e2e/measure-macos.sh stop-error > /tmp/gagal-tutup.json
(cd tests/e2e/measure && blood check && BLOOD_NO_VERDICT_CACHE=1 blood test)
```

Tiga kasus terakhir menghasilkan status gagal dan JSON dengan alasan. Opsi `close` dan `deny` juga menguji kegagalan sumber Host. Alat Blood mandiri ini berada di luar workspace agar kedua aplikasi dan RTC tetap bisa dibangun terpisah. Skrip membangun alat, menjalankan dua program Blood dan menunggu keduanya berakhir. Direktori signaling privat hanya menerima offer, request dan answer. Skrip menghapus berkas sementara saat keluar. Nomor sesi acak mengikat kedua hasil lokal. `STREAMLY_MEASURE_SESSION` bernilai positif mengaktifkan pengukuran untuk satu sesi desktop otomatis. Pilihan sintetis pertama memakai `choice_id=1`. Hasil hanya menyimpan waktu, penghitung, ID, metadata uji dan alasan yang tetap. Revisi bertanda `+dirty` bila checkout memuat perubahan lokal.

Alat menghitung selisih dalam ns dari CLOCK_MONOTONIC pada satu Mac. Nol pada peristiwa berarti waktu hilang. Durasi yang belum dapat dihitung bernilai `null`. Seed 1 memilih urutan uji tetap. Pembanding memerlukan metode, beban dan seed yang sama dan lengkap serta sesi berhasil. Setiap baris berisi ID sesi, waktu bolak balik dan waktu sampai perubahan teramati dalam ns. Anda bisa menjalankan `blood build -o /tmp/report` dari direktori ini lalu memakai `/tmp/report compare A.json B.json` langsung.

## Membaca hasil

* `captured` menghitung sampel lengkap ScreenCaptureKit Host sampai penghentian penerimaan. `capture_ns` adalah waktu callback menerima sampel. Nomor dan waktu ikut melalui closure encoder sampai pembacaan data. `not_submitted` mencakup sampel yang tersisih ketika encoder sibuk, saat menunggu koneksi, penggantian hasil dan akhir tangkapan. `submit_ns` diambil saat pengajuan video. `queued` berasal dari snapshot RTC sebelum tutup. `sent_packets` termasuk `rtx_packets`. Alat mencocokkan jumlah paket primer dengan total hasil pengajuan.
* `rtp` Host adalah waktu RTP 90 kHz yang diperpanjang. Viewer mencatat 32 bit bawah. Pencocokan memakai sesi dan jarak modular dari waktu pertama Host. Rentang dibatasi di bawah setengah putaran per sesi. `pairs` menghubungkan nomor tangkapan dengan waktu Viewer melalui nilai ini. `host_unpaired` memuat semua pengajuan tanpa pasangan, termasuk `submitted_after_viewer_close` yang terjadi setelah Viewer menutup sesi. `viewer_unpaired` menandai sampel Viewer tanpa pasangan sah. Sampel tanpa pasangan dapat berasal dari penggantian, kehilangan, atau penutupan. Selisih jumlah gambar saja tidak membuktikan kehilangan paket.
* `decoded_ns` adalah saat UI melihat hasil dekode tersedia. `gpu_sync_ns` adalah batas atas setelah `read_pixels` mengulang perintah Metal, menunggu GPU dan menyalin piksel. Keduanya mencakup waktu penjadwalan. `changed_rtp_extended` menunjukkan gambar yang lulus uji pola Metal. `observed_ns` adalah waktu callback ScreenCaptureKit terpisah yang mengenali pilihan pada area video di jendela Viewer sesudah pola awal. Pengamatan bisa terlambat satu atau beberapa interval tangkap. Banyak frame dapat memuat pilihan yang sama. Pengamat mengukur perubahan pilihan dan tidak mengidentifikasi frame unik atau waktu panel fisik.
* `sent_ns` mengawali pengiriman. Host menerima pilihan pada `accepted_ns` dan menerapkannya ke jendela pada `applied_ns`. `input_rtt_ns` berakhir saat Viewer memeriksa balasan. `input_to_window_ns` berakhir saat piksel pilihan teramati. Pada kasus `late-picture`, balasan bisa mendahului penerapan ke jendela. Saat `hold`, periksa `viewer.replaced` dan waktu RTP pengganti. Kasus tersebut memakai beban yang berbeda dari pengukuran biasa.
