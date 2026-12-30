# Hasil 0033 pada macOS arm64

**Lulus AC-1 sampai AC-5.** [Host](../../../apps/desktop/host/README.md#jendela-desktop) menangkap satu jendela uji miliknya. [Viewer](../../../apps/desktop/viewer/README.md#jendela-desktop) memeriksa penanda bergerak, mengirim pilihan melalui kanal input lalu mencocokkan 17 atau 42 pada video dengan tanda terima. Kedua aplikasi memakai WebRTC IPv4 lokal dan hanya bertukar SDP melalui berkas privat.

Astra memimpin dan memeriksa desain bersama subagen Astra. Sol mengimplementasikan kedua aplikasi dan pengujian. [Verifikasi](development-report.md) mencatat satu kegagalan bind saat Chromium juga berjalan. [Ulasan independen](review-report.md) meminta perbaikan pelaporan kesalahan penghentian dan tes konversi H.264. Setelah Sol memperbaiki keduanya, reviewer Astra baru menyetujui seluruh diff dengan satu catatan. Panduan aplikasi kini menyebut kebutuhan API macOS 14.4.

[Tester Sol](test-report.md) menguji pohon yang diulas, `30b8b319ea254e38022786a702ba3c82b986796d`. Seluruh 15 perintah lulus. Workspace dan build bersih masing-masing lulus 177 tes dan tujuh sesi desktop. Semua 28 bind ulang berhasil. Regresi pengirim Chromium lulus 38/38 dan Host 2/2. Kegagalan bind dan tes ACK lama yang sempat gagal saat ulasan tidak terulang pada tes akhir. Penyebab keduanya belum diketahui.

Build bersih memakai CMake native, cache kosong dan PATH tanpa Python. Pemeriksaan proses memakai sampel. Klik otomatis melalui antrean jendela. Penolakan izin dan galat penghentian disimulasikan. Bukti piksel 120 × 80 pada satu Mac tidak mengukur waktu panel fisik atau kinerja 1080p60.

Satu commit untuk tugas desktop pada main tanpa PR. Perubahan sesudah pengujian terbatas pada dokumentasi, status, laporan dan graf. Paket RTC dan skrip pengirim tetap sama dengan basis `aec4fdd`. Untuk kembali ke mode acuan, balikkan commit 0033 dan jalankan tes Viewer 0032.
