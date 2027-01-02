# 0027. Workspace Streamly RTC dan Host

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Pengembang dapat membangun Host macOS sebagai konsumen paket `streamlyrtc`. Pengirim yang ada menjadi uji pertama batas paket sebelum receiver ditambahkan.

**Done when:** Dari checkout bersih, Host memakai API publik RTC untuk mengirim H.264 dan membalas input ke browser uji. Paket RTC lulus pengujian sendiri dan bersama workspace. Skrip uji serta pengukuran masih dapat membaca revisi sebelum dan sesudah perpindahan.

## Batas dan bukti

Paket RTC membawa kode native, petunjuk penyiapan dependensi dan lisensinya. Satu program pemakai di luar workspace dapat dibangun dan dijalankan tanpa mengakses direktori induk proyek. Viewer bergabung di [0030](0030-kanal-input-dibuka-oleh-viewer.md).

Bertumpu pada [pengirim yang ada](0002-video-dan-input-dalam-satu-sesi-ipv4.md) dan [pengukuran 0026](0026-pengukuran-kinerja-sesi.md).

## Tahapan

* [x] Rancang (spec) · `/architect Workspace Streamly RTC dan Host`
* [x] Kembangkan paket dan Host (AC-1 sampai AC-4)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS · done

[Spesifikasi](../specs/0027-workspace-streamly-rtc-dan-host.md) · [Hasil](0027-workspace-streamly-rtc-dan-host/final-report.md)

[Sebelumnya 0026](0026-pengukuran-kinerja-sesi.md) · [Berikutnya 0028](0028-tawaran-sdp-dan-jawaban-receiver.md)
