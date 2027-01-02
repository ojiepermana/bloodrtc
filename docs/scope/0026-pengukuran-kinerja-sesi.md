# 0026. Pengukuran kinerja sesi · done

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 9. Kompatibilitas

Pengembang perlu dapat membandingkan kelancaran video, latensi pesan, kehilangan, pemulihan, beban CPU dan memori saat jaringan stabil atau memburuk. Perbandingan menyebut beban media, jumlah sesi, kondisi jaringan dan titik ukur.

**Done when:** Hasil lokal dapat dibedakan dari pengamatan penerima dan dari simulasi. Penilaian menyertakan kondisi pengukuran sehingga perubahan kualitas dapat ditelusuri tanpa menganggap angka proyek asal sebagai janji.

## Tahapan

* [x] Rancang (spec) · `/architect Pengukuran kinerja sesi`
* [x] Kembangkan · `/develop Pengukuran kinerja sesi`
    * [x] Tetapkan lingkungan, beban, titik ukur dan rumus yang dapat diperiksa dengan data acuan. (AC-1, AC-2)
    * [x] Ukur media, pesan dan sumber daya proses selama kondisi stabil, gangguan dan pemulihan. (AC-2, AC-3, AC-4)
    * [x] Bandingkan percobaan yang setara dan laporkan kegagalan serta data hilang dalam catatan lokal. (AC-1, AC-4, AC-5)
* [x] Verifikasi · `/check verify Pengukuran kinerja sesi`
* [x] Uji · `/test Pengukuran kinerja sesi`

[Spesifikasi 0026](../specs/0026-pengukuran-kinerja-sesi.md)

## Batas bukti

* **[Hasil macOS](0026-pengukuran-kinerja-sesi/final-report.md).** Satu sesi Chrome dan Blood pada IPv4 loopback. Linux dan Windows ditunda. [Uji akhir](0026-pengukuran-kinerja-sesi/test-report.md) mencatat hasil per pengulangan.

* **Acuan C.** Dari delapan program uji, baru `test_sdp` dan `test_bwe` yang tercatat lulus secara lokal di macOS arm64. Enam lainnya ditelaah dari kode. Simulasi, peer lokal, dan browser nyata menjawab pertanyaan berbeda.
* **Blood.** Demo perhitungan tidak membuktikan interoperabilitas. Angka kinerja dari lingkungan pengukuran asal belum bisa diterapkan pada pustaka Blood.
* **Data lokal.** Statistik dan pengukuran berada di sisi aplikasi serta penerima yang diamati. Pelacakan pengguna dan pengiriman telemetri ke layanan luar berada di luar cakupan.

[Sebelumnya 0025. Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md) · [Berikutnya 0027. Workspace Streamly RTC dan Host](0027-workspace-streamly-rtc-dan-host.md)
