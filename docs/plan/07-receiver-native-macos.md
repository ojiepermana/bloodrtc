# 7. Streamly Receiver native untuk macOS

[Indeks plan](README.md) · [Indeks scope](../scope/index.md) · [Mulai dari 0027](../scope/0027-workspace-streamly-rtc-dan-host.md)

**Tujuan pertama.** Dua aplikasi Blood di satu Mac dapat saling terhubung. Viewer menerima video H.264 dari Host. Ketika pengguna memilih item di Viewer, pilihan itu berubah di jendela Host dan terlihat kembali melalui video. [Scope 0033](../scope/0033-sesi-desktop-macos-tanpa-python.md) membuktikan alur ini tanpa aiortc atau penghubung Python.

**Tujuan pemisahan.** Pengembang bisa mengambil paket RTC saja, lalu memakai revisi yang sama di Host dan Viewer dari repositori lain. [Scope 0039](../scope/0039-uji-pemisahan-rtc-host-dan-viewer.md) menguji perpindahan tersebut di direktori sementara. Rencana ini belum memindahkan kode atau menerbitkan paket.

## Tiga paket dengan satu arah dependensi

Struktur berikut adalah sasaran bertahap. Nama paket pustaka tetap `streamlyrtc` agar aplikasi yang sudah memakai pengirim tidak perlu mengganti nama API. Host dan Viewer adalah dua program terpisah.

```text
workspace.blood
packages/
  rtc/
    package.blood
    native/
    scripts/
    README.md
apps/
  desktop/
    host/
      package.blood
      native/
      README.md
    viewer/
      package.blood
      native/
      README.md
tests/
  e2e/
docs/
  plan/
  scope/
  specs/
```

Sumber Blood dan pengujian unit tinggal di paket pemiliknya. Struktur ini hanya menunjukkan batas paket. Setiap paket membawa petunjuk build, contoh pemakaian, lisensi dan pemberitahuan dependensi yang diperlukan. Pengujian yang membutuhkan kedua aplikasi tinggal di `tests/e2e`. Direktori itu boleh menjalankan program lewat antarmuka publik, tetapi tidak boleh menyediakan kode yang diperlukan salah satu paket saat dibangun sendiri.

| Paket | Tanggung jawab | Batas |
|---|---|---|
| `packages/rtc` | Pengirim dan penerima, SDP, ICE, DTLS, SRTP, SCTP, RTP, RTCP, antrean dan statistik | Mengekspos API Blood untuk media terenkode dan pesan. Tidak mengimpor aplikasi, UI atau framework tangkapan layar. |
| `apps/desktop/host` | Memilih sumber yang diizinkan, menangkap jendela, mengodekan video, menanggapi permintaan keyframe dan menerapkan pilihan uji | Hanya memakai API publik RTC. Tidak membaca keadaan internal Viewer. |
| `apps/desktop/viewer` | Membuka sesi penerima, mendekode frame, menampilkan tekstur dan mengirim pilihan | Memiliki decoder serta sumber daya GPU. Tidak mengimpor kode Host. |

**Satu pustaka RTC cukup untuk tahap ini.** Pengirim dan penerima memakai kembali kode pengelolaan identitas, soket dan transport. Setiap sesi memiliki identitas dan keadaan sendiri. Pisahkan logika peran di dalam paket agar tipe privat transport tetap tersembunyi. Tambahkan paket bersama hanya jika dua konsumen memerlukan kontrak yang bisa diuji dan diberi versi sendiri.

**Arah dependensi saat build** adalah `Host → streamlyrtc ← Viewer`. Saat berjalan, kedua aplikasi bertukar SDP melalui jalur lokal tepercaya, lalu memakai WebRTC untuk video dan input. Video dan input tidak boleh mengalir melalui memori bersama, berkas video, atau pemanggilan langsung antaraplikasi. Viewer tablet dan ponsel kelak dapat menjadi konsumen lain dari API RTC yang sama tanpa menyalin kode macOS.

## Bagian yang digantikan

Uji sebelumnya memakai aiortc untuk membuat tawaran, menerima WebRTC dan merakit paket. Python juga memulai proses, membawa SDP, meneruskan frame dan menyatukan hasil. Menghapus satu impor saja masih menyisakan ketergantungan pada proses tersebut.

| Pekerjaan | Pemilik sesudah migrasi | Bukti |
|---|---|---|
| Menawarkan video dan data, menerima jawaban, memilih jalur dan membentuk koneksi terlindungi | Receiver Blood dalam RTC | [0028](../scope/0028-tawaran-sdp-dan-jawaban-receiver.md) dan [0029](../scope/0029-koneksi-ipv4-terlindungi-untuk-receiver.md) |
| Membuka kanal, mengirim pilihan dan menerima balasan | Receiver Blood dan API pesan yang ada | [0030](../scope/0030-kanal-input-dibuka-oleh-viewer.md) |
| Memeriksa SRTP, merakit H.264 serta menyerahkan frame utuh | Receiver Blood dalam RTC | [0031](../scope/0031-frame-h264-dari-paket-srtp.md) |
| Menjalankan dua program, menukar SDP lokal dan memanggil API media | Host dan Viewer Blood | [0032](../scope/0032-viewer-macos-menampilkan-video-dan-input.md) dan [0033](../scope/0033-sesi-desktop-macos-tanpa-python.md) |
| Menangani waktu tunggu, kehilangan dan umpan balik | Receiver Blood dalam RTC | [0034](../scope/0034-antrean-penerima-dengan-batas-waktu.md), [0035](../scope/0035-laporan-rtcp-dan-pemulihan-gambar.md) dan [0036](../scope/0036-pemulihan-paket-nack-dan-rtx.md) |
| Mencatat hasil, mencocokkan penanda dan menghitung metrik | Statistik RTC dan alat uji Blood | [0037](../scope/0037-statistik-dan-pengukuran-receiver-blood.md) dan [0038](../scope/0038-validasi-desktop-native-1080p60.md) |

**Native dalam Blood** berarti Blood mengendalikan negosiasi, keadaan sesi, penerimaan media dan loop aplikasi. Pustaka transport native yang sudah ada tetap dapat dipakai lewat FFI. Host mengakses ScreenCaptureKit dan encoder VideoToolbox melalui adapter lokal. Viewer memakai decoder VideoToolbox, Metal dan Blood UI. Tipe seperti `CVPixelBuffer` tidak masuk API publik RTC. Tidak ada mesin WebRTC lain di belakang API penerima atau proses yang meneruskan tiap frame.

## Jalur pertama dan perluasannya

**Fase 10, 0027 sampai 0031.** Mulai di [0027](../scope/0027-workspace-streamly-rtc-dan-host.md) dengan pengirim yang sudah berfungsi sebagai uji migrasi. Tambahkan kemampuan menawarkan sesi ke pengirim itu. Buktikan pesan bolak balik terlebih dahulu, kemudian satu pilihan yang mengubah frame H.264 pada koneksi yang sama. Host boleh memakai gambar acuan sebelum penangkapan jendela masuk.

* Pertahankan perilaku pengirim dan uji browser yang sudah lulus. Perluas penjawab SDP yang ada dengan peran pembuat tawaran yang memvalidasi jawaban. Pisahkan peran pemilih jalur ICE dari peran DTLS.
* Gunakan satu pemilik I/O per sesi. Hanya peer terpilih dengan persetujuan aktif dan identitas terverifikasi yang dapat memasok media. Arah penerimaan perlu memeriksa SRTP, selain pemeriksaan SRTCP yang sudah tersedia.
* Viewer membuka kanal `input` dan menunggu konfirmasi. Transport tersambung, kanal siap dan frame siap didekode adalah tiga keadaan berbeda. Tutup dengan aman pada setiap keadaan.

**Fase 11, 0032 dan 0033.** Sambungkan frame ke decoder dan renderer, kemudian ganti gambar acuan dengan jendela yang ditangkap langsung. Decoder yang lambat tidak boleh menahan pemrosesan input. Pisahkan waktu pelepasan buffer RTC dari waktu GPU selesai membaca tekstur. Buktikan sesi baru sesudah penutupan dan periksa apa yang terjadi bila sumber menghilang.

**Fase 12, 0034 sampai 0036.** Tambahkan pengurutan dan batas tunggu sebelum meminta perbaikan. Mulai dari laporan penerimaan dan pemulihan gambar utuh. Berikutnya uji pengiriman ulang saat masih ada waktu. Hanya tawarkan kemampuan yang telah diimplementasikan pada kedua sisi. Pertahankan jalur tanpa RTX.

**Fase 13, 0037 sampai 0039.** Ukur jalur yang sama dan ulangi di luar workspace. Simpan hasil per sesi, identitas revisi, mesin, beban dan metode. Perubahan struktur repo harus dapat diuji terpisah dari perubahan kualitas video.

## Migrasi yang dapat dibalik

1. **Catat kondisi awal.** Jalankan `blood check`, `blood test`, uji sesi, video dan browser macOS dari tata letak lama. Pertahankan nama program publik. Simpan bukti yang sudah ada untuk 0024 sampai 0026.
2. **Pindahkan satu batas sekaligus.** Di 0027, pindahkan paket pengirim beserta FFI dan tesnya ke `packages/rtc`. Tambahkan Host yang memakai paket itu. Viewer bergabung di 0030. Daftarkan hanya anggota yang sudah bisa dibangun di `workspace.blood`.
3. **Uji tanpa asumsi lokasi.** Jalur pustaka native mengikuti paket pemilik. Sediakan cara menyiapkan dependensi dari cache kosong. Jangan bergantung pada `.rtc-deps` milik checkout lain. Audit skrip sesi, video dan pengukuran yang saat ini menyalin `*.blood` serta `native/` dari akar. Pilih tata letak sesuai revisi yang diuji. Jika regresi muncul, pulihkan tata letak terakhir yang lulus sebelum mengubah perilaku protokol.
4. **Buktikan konsumsi eksternal sejak awal.** Di 0027, bangun satu konsumen di luar workspace. Di 0039, ulangi untuk kedua aplikasi. Gunakan subdirektori `packages/rtc` bila sumber masih monorepo, lalu uji juga saat paket berada di akar repo sendiri. Gunakan dependensi anggota lokal saat pengembangan dan `.Git` dengan `rev` serta `path` bila diperlukan saat pemisahan. Perubahan dibatasi pada `package.blood`, pengaturan izin build dan `package.lock`. Tidak ada suntingan kode aplikasi.
5. **Jaga batas rilis.** Catat versi API RTC dan versi format pesan aplikasi secara terpisah. Host dan Viewer dapat dirilis pada waktu berbeda. Simpan contoh pesan yang sama sebagai data uji kompatibilitas, petunjuk tes per paket dan cara kembali ke revisi sebelumnya. Jika build memerlukan salinan tersembunyi dari monorepo, pemisahan belum lulus.

## Bukti penerimaan macOS

| Pemeriksaan | Cara menilai |
|---|---|
| Kemandirian | Siapkan build native bersih dengan alat sistem, termasuk CMake yang tersedia langsung. Pastikan tidak ada pemasangan aiortc, pemanggilan Python, lingkungan virtual atau layanan penghubung yang dibutuhkan untuk build, menjalankan sesi dan menghitung hasil baru. Alat regresi lama boleh tetap terisolasi. |
| Kesetaraan fungsi | Satu jendela Host terpilih, satu Viewer, IPv4 loopback, H.264 dan kanal `input`. Cocokkan nomor pilihan dengan balasan dan perubahan gambar. Tutup, periksa pelepasan port dan buffer, lalu sambungkan ulang. |
| Kelancaran | Target awal 1920 × 1080 pada 60 Hz. Ulangi tiga kali dengan 1.080 pembaruan sumber per sesi. Nilai indeks 181 sampai 1020 dan laporkan seluruh sesi secara terpisah. Cocokkan 840 penanda unik per rentang stabil dan satu perintah per detik. Tambahkan kontrol keempat tanpa pengamat Viewer. |
| Waktu dan biaya | Bedakan waktu capture sampai GPU selesai, capture sampai teramati di jendela, gambar sumber sampai Viewer, RTT pesan dan perintah sampai perubahan terlihat. Catat median serta P95, waktu GPU per frame, GPU sistem dengan beban latar, CPU tiap proses dalam persen satu inti dan bitrate aktual. Waktu pengamatan jendela tidak membuktikan waktu panel fisik. |
| Pembandingan | Hasil lama dengan aiortc hanya acuan metode. Perbandingan angka memerlukan rekaman yang sepadan dan metadata lengkap. Jika data lama tidak tersedia, laporkan pengukuran native sendiri. Kegagalan dan sampel hilang tetap terlihat. |

## Batas versi pertama

Prioritas saat ini adalah macOS Apple Silicon pada satu Mac. Uji LAN dua Mac, audio Opus di penerima, HEVC, IPv6 penerima, adaptasi lanjutan, kendali keyboard dan mouse global, pairing produk, serta aplikasi tablet dan ponsel menunggu scope tersendiri. Kemampuan pengirim yang sudah teruji tetap dipertahankan. Linux dan Windows tetap ditunda. Tidak ada perubahan status untuk 0024 dan 0025.
