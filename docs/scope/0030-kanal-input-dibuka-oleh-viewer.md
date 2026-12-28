# 0030. Kanal input dibuka oleh Viewer · done

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Viewer macOS pertama mengirim satu pilihan bernomor kepada Host dan menerima balasan. Aplikasi Blood membuka kanal `input` sendiri melalui sesi yang sudah terlindungi.

**Done when:** Kanal terbuka sekali setelah konfirmasi DCEP pada aliran SCTP yang sesuai peran DTLS. Host menerima pilihan dan mengembalikan nomor yang sama. Uji pesan sebelum siap, batas ukuran, pembukaan ganda dan penutupan saat ada pesan tertunda.

## Batas dan bukti

Viewer dan Host menjadi dua program Blood yang dapat dijalankan langsung. Gunakan pertukaran SDP lokal tanpa perantara Python. Tetapkan versi format pesan pilihan di lapisan aplikasi. RTC cukup membawa byte. Data uji hanya mengubah pilihan di aplikasi contoh.

Bertumpu pada [0029](0029-koneksi-ipv4-terlindungi-untuk-receiver.md).

## Tahapan

* [x] Rancang (spec) · `/architect Kanal input dibuka oleh Viewer`
* [x] Kembangkan kanal input dan kedua aplikasi (AC-1 sampai AC-5)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0030-kanal-input-dibuka-oleh-viewer.md) · [Hasil](0030-kanal-input-dibuka-oleh-viewer/final-report.md)

[Sebelumnya 0029](0029-koneksi-ipv4-terlindungi-untuk-receiver.md) · [Berikutnya 0031](0031-frame-h264-dari-paket-srtp.md)
