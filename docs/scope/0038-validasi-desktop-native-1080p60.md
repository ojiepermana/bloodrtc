# 0038. Validasi desktop native 1080p60 · done · Beta

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 13. Validasi dan pemisahan

Pengembang dapat menilai apakah Receiver Blood menggantikan jalur lama pada satu Mac. Pengukuran mengulang alur jendela sumber, video balik dan perubahan pilihan pada resolusi 1920 × 1080.

**Done when:** Tiga sesi utama memenuhi target 840 penanda unik berurutan dalam 14 detik stabil per sesi dan semua perubahan input teramati. Satu kontrol tanpa pengamat Viewer tetap mengukur penyelesaian GPU. Laporkan juga pemanasan, kegagalan dan penutupan setiap sesi.

## Batas dan bukti

Catat median dan P95 latensi video serta respons visual, RTT pesan, CPU per proses, GPU sistem, waktu perintah GPU dan bitrate. Periksa dimensi sumber dan tujuan, proses serta dependensi. Pisahkan hasil loopback dari LAN dan catat bila acuan lama tidak sebanding.

Bertumpu pada [0037](0037-statistik-dan-pengukuran-receiver-blood.md).

## Tahapan

* [x] Rancang (spec) · `/architect Validasi desktop native 1080p60`
* [x] Kembangkan pengukuran desktop
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] done

[Spesifikasi](../specs/0038-validasi-desktop-native-1080p60.md) · [Hasil](0038-validasi-desktop-native-1080p60/final-report.md)

[Sebelumnya 0037](0037-statistik-dan-pengukuran-receiver-blood.md) · [Berikutnya 0039](0039-uji-pemisahan-rtc-host-dan-viewer.md)
