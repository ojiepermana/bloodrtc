# 0025. Interoperabilitas browser desktop

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0025](../scope/0025-interoperabilitas-browser-desktop.md) · Beta

## Summary

Sembilan pasangan pengirim dan keluarga browser menjadi target verifikasi nyata. Satu hasil dasar memerlukan gambar, suara, input dan balasan pada sesi yang sama. Setiap codec tambahan memiliki catatan bukti sendiri.

## Context

Peer C dapat memeriksa paket tanpa menampilkan gambar. Browser dapat menerima SDP namun gagal mendekode profil, memutar audio atau membuka kanal. Sistem penerima boleh berbeda dari pengirim.

## Requirements

Sebagai pengembang integrasi, saya ingin mengetahui fitur yang telah terbukti bekerja pada satu kombinasi browser dan pengirim tertentu.

* **AC-1** Setiap pasangan target memiliki hasil tersendiri dari browser desktop nyata, dengan versi dan platform kedua sisi diketahui.
* **AC-2** Sesi H.264 menampilkan gambar berubah, memutar Opus, serta mengirim input dan menerima balasan yang sesuai.
* **AC-3** HEVC Main dan Main10 diperiksa terpisah ketika ditawarkan. Pilihan cadangan, ekstensi yang tidak ditawarkan dan kegagalan dekode dapat dibedakan.
* **AC-4** Setelah perubahan audio, video serta pesan baru tetap berfungsi. Penutupan selesai di pengirim dan browser.
* **AC-5** Catatan pengamatan cukup untuk mengulang kasus tanpa menyimpan SDP mentah atau data desktop pribadi.

## Options considered

* **Mengandalkan peer lokal dan parser** memudahkan regresi deterministik, tetapi tidak menguji pemutaran browser.
* **Menguji pasangan nyata dan menyimpan hasil per kemampuan** menuntut beberapa perangkat serta pemisahan kendala lingkungan dari kegagalan produk.

## Decision

Gunakan matriks scope 0025. Bandingkan tawaran, jawaban, statistik pengirim dan pengamatan penerima untuk setiap percobaan. Gunakan API WebRTC browser dan bukti tampilan atau pemutaran aktual.

## Rationale

Satu keberhasilan negosiasi Main10 belum membuktikan dekode. Sebaliknya, keberhasilan H.264 saat Main10 tidak ditawarkan menunjukkan bahwa pilihan cadangan bekerja.

## Feature design

### Matriks rencana

| Pengirim | Chrome desktop | Firefox desktop | Safari desktop pada macOS |
|---|---|---|---|
| macOS | M1 | M2 | M3 |
| Linux | L1 | L2 | L3 |
| Windows | W1 | W2 | W3 |

Kode sel mengidentifikasi target. Seluruh hasil awal berstatus `NotRun`. Untuk setiap percobaan catat `run_id`, sel, tanggal, lingkungan 0024, OS dan arsitektur penerima, nama serta versi browser, jalur IP, codec dan profil sumber, PT, arah, RTX, TWCC, `transport-cc`, playout, Opus, stereo dan batas pesan. Gunakan `None` atau `Unavailable` bila tidak ada nilai. Catat pilihan yang ditawarkan, yang diterima, dan yang diamati secara terpisah.

### Prosedur dan bukti

1. Gunakan pola video sintetis bernomor dan nada referensi. Di browser buat `RTCPeerConnection`, penerima video serta audio dan `createDataChannel("input")`. Buat offer, pasang deskripsi lokal dan tunggu pengumpulan kandidat selesai. Teruskan SDP akhir ke `answer` melalui jalur uji tepercaya. Pasang jawaban sebagai deskripsi remote.
2. Setelah interaksi pengguna yang dibutuhkan untuk pemutaran, periksa dua nomor gambar berbeda pada elemen video dan keluaran nada pada jalur audio. Catat kemajuan `framesDecoded` atau data penerima lain yang tersedia dari `getStats()`. Paket diterima saja belum membuktikan pemutaran. Catat kegagalan izin pemutaran terpisah dari dekode.
3. Kirim `ping-<run_id>-1` dari kanal terbuka. Cocokkan satu callback aplikasi dan `pong-<run_id>-1` pada browser, lalu periksa biner dan pesan kosong 0016. Nonaktifkan audio melalui tawaran baru, aktifkan kembali, periksa suara serta nomor gambar yang lebih baru dan ganti nomor ping setiap tahap. Akhiri uji dari pengendali kedua sisi. Di browser panggil `RTCDataChannel.close()` lalu `RTCPeerConnection.close()`. Catat `readyState` kanal dan `connectionState` koneksi sampai keduanya `closed`. Di pengirim panggil `close` dan periksa bind ulang. Gunakan batas pengamatan awal 5 detik per sisi sejak perintah tutup, catat jika terlampaui. Penutupan lokal satu sisi tidak membuktikan sisi lain menerima sinyal. Bila menguji penghentian asosiasi dari peer secara terpisah, periksa SHUTDOWN atau ABORT 0015 dan status SCTP pengirim.
4. Buat sesi terpisah untuk HEVC dan Main10. Pilih profil sebelum `answer`. Bila tidak ada profil yang diminta, bandingkan hasil cadangan 0008 dan dekode aktual. Verifikasi ekstensi hanya bila dinegosiasikan dengan bukti paket atau pengamatan yang mendukung. Jangan menyimpulkan dukungan dari nama browser.

### Klasifikasi hasil

`Pass` membutuhkan bukti seluruh kondisi untuk skenario itu. `Fail` mencatat tahap pertama yang tidak sesuai dan kejadian terakhir. `NotOffered` berlaku untuk kemampuan opsional yang tidak ditawarkan, dengan hasil cadangan tersendiri. `Blocked` menandai lingkungan, perangkat atau izin uji tidak tersedia. `NotRun` berarti belum dicoba. Catat waktu tunggu yang dipilih pelaksana dan apakah percobaan dihentikan olehnya. Sel dasar belum lulus bila salah satu bukti dasar hilang. Dukungan pengirim untuk kedua profil HEVC tetap diuji melalui 0024.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2, AC-5 | Jalankan M1 hingga W3 pada browser nyata dengan gambar bernomor dan nada yang diketahui. | Setiap sel yang lulus memiliki dua bukti media, isi pertukaran, versi dan catatan fitur. Peer pengganti tidak mengisi sel. |
| AC-3 | Utamakan Main10 saat hanya H.264 tersedia lalu pada peer yang menawarkan profil 2. | Kasus pertama `NotOffered` untuk Main10 dengan hasil H.264 terpisah. Kedua memerlukan dekode Main10. Kegagalan setelah negosiasi dicatat `Fail`. |
| AC-2, AC-4 | Matikan dan hidupkan audio di sesi yang sama lalu kirim ping dengan nomor baru di tiap tahap. | Hanya suara yang berhenti dan kembali. Gambar dan balasan cocok, port dibebaskan setelah tutup. |
| AC-5 | Uji laporan tanpa versi browser atau hanya menyertakan `connected`. | Catatan tidak dapat diberi `Pass`. |
| AC-4 | Tutup kedua sisi. Dalam uji negatif simpan hanya bukti port pengirim bebas. | Uji lengkap memerlukan kedua status browser `closed` dan port bebas. Bukti sisi pengirim saja tidak memenuhi penutupan browser. |

## Build plan

1. Lengkapi satu sesi browser dari offer sampai bukti pemutaran dan balasan. (AC-1, AC-2)
2. Ulangi dengan pilihan profil dan renegosiasi serta periksa penutupan. (AC-3, AC-4)
3. Catat sembilan kombinasi dengan hasil dan keterbatasan yang terpisah. (AC-1, AC-5)

## Consequences

Biaya verifikasi bergantung pada ketersediaan browser dan perangkat nyata. **Tambahan terhadap uji C** mencakup pemutaran dan pesan sesudah renegosiasi. Tidak ada klaim kompatibilitas berdasarkan nama keluarga atau versi browser yang belum diamati.

## References

[Plan 5](../plan/05-pengujian.md) · [run_session_scenario](../../tailrtc/tests/test_session.c#L3) · [Sesi audio dan kanal](../../tailrtc/tests/session/audio.c#L47) · [run_h265_main10_negotiation_scenario](../../tailrtc/tests/session/negotiation.c#L332) · [Pemilihan Main10](../../tailrtc/tests/test_sdp.c#L715)

[W3C WebRTC](https://www.w3.org/TR/webrtc/) · [W3C WebRTC Statistics](https://www.w3.org/TR/webrtc-stats/) · [RFC 9429](https://datatracker.ietf.org/doc/html/rfc9429) · [RFC 8834](https://datatracker.ietf.org/doc/html/rfc8834) · [RFC 8831](https://datatracker.ietf.org/doc/html/rfc8831)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0008 · Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0016 · Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0024 · Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md) · [0026 · Pengukuran kinerja sesi](0026-pengukuran-kinerja-sesi.md).
