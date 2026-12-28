# 0039. Uji pemisahan RTC, Host dan Viewer · done · GA

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 13. Validasi dan pemisahan

Pemelihara dapat mengembangkan tiga paket bersama atau memindahkan setiap paket ke repositori sendiri. Bukti pemisahan harus bisa diulang tanpa menerbitkan repositori baru.

**Done when:** Dalam tiga direktori Git sementara di luar workspace, RTC lulus uji mandiri. Kedua aplikasi dibangun secara terpisah memakai revisi RTC yang dikunci tanpa perubahan sumber aplikasi. Keduanya mengulang video dan input 0033, lalu mode workspace tetap lulus.

## Batas dan bukti

Uji dari cache kosong dengan persiapan dependensi native terdokumentasi. Periksa izin FFI, berkas kunci, lisensi, kontrak kompatibilitas dan tes milik paket. Pasangan dengan format signaling atau pesan pilihan yang tidak kompatibel harus berhenti dengan alasan yang jelas sebelum menerapkan input. Uji tanpa akses ke folder induk, artefak lama atau kode privat aplikasi lain.

Bertumpu pada [0038](0038-validasi-desktop-native-1080p60.md).

## Tahapan

* [x] Rancang (spec) · `/architect Uji pemisahan RTC, Host dan Viewer`
* [x] Kembangkan uji pemisahan
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] Dokumentasikan hasil
* [x] done

[Spesifikasi](../specs/0039-uji-pemisahan-rtc-host-dan-viewer.md) · [Hasil](0039-uji-pemisahan-rtc-host-dan-viewer/final-report.md)

[Sebelumnya 0038](0038-validasi-desktop-native-1080p60.md)
