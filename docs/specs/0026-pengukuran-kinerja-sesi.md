# 0026. Pengukuran kinerja sesi

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0026](../scope/0026-pengukuran-kinerja-sesi.md) · Beta

## Summary

Pengukuran sesi memisahkan pengamatan aplikasi, jaringan dan penerima. Setiap perbandingan mencantumkan beban, waktu, sumber data dan kondisi jaringan agar perubahan hasil dapat ditelusuri.

## Context

Angka dari proyek asal menggunakan perangkat, penerima dan perantara gangguan tertentu. Penghitung lokal juga dapat naik tanpa penerimaan di peer. Membandingkan dua angka tanpa menyamakan titik ukur dapat menghasilkan kesimpulan yang salah.

## Requirements

Sebagai pengembang, saya ingin membandingkan dua revisi secara berulang dan mengetahui apakah perubahan terjadi di antrean, jaringan, dekode atau pemutaran.

* **AC-1** Setiap hasil menyebut jenis bukti, kedua lingkungan, beban, jumlah sesi, profil jaringan dan rentang waktu pengamatan.
* **AC-2** Kelancaran gambar, laju kirim, latensi pesan, kehilangan dan pemulihan memiliki satuan, titik awal, titik akhir dan aturan untuk sampel hilang.
* **AC-3** CPU dan memori dicatat dengan ruang lingkup proses dan metode yang sama untuk dua hasil yang dibandingkan.
* **AC-4** Laporan membedakan jaringan stabil, gangguan dan pemulihan, mengungkap percobaan gagal serta menolak perbandingan yang tidak sepadan.
* **AC-5** Seluruh catatan tetap lokal dan tidak menetapkan janji kinerja numerik.

## Options considered

* **Satu skor per sesi** memudahkan pengurutan, tetapi dapat menyembunyikan pesan hilang dan waktu tunggu ekstrem.
* **Serangkaian pengamatan per interval dan titik ukur** membutuhkan catatan lebih besar dan memungkinkan pemeriksaan penyebab perubahan.

## Decision

Bandingkan skenario berpasangan dengan sumber media dan kondisi yang sama. Simpan pengukuran lokal, simulasi, peer terkendali dan browser nyata dalam kelompok berbeda sesuai plan 05.

## Rationale

Penurunan laju pengirim saat kehilangan meningkat bisa merupakan respons yang diharapkan. Hanya pengamatan bersama di pengirim dan penerima yang dapat memperlihatkan apakah tampilan di penerima lebih lancar.

## Feature design

### Rekaman satu percobaan

`Run` memiliki `run_id: str` unik lokal, revisi, lingkungan 0024, peer atau sel 0025, jenis bukti, metode ukur, seed bila simulasi, pengulangan, jumlah sesi, resolusi, fps masukan, codec, profil, pola keyframe, bitrate, MTU, Opus, pola pesan dan ukuran byte. `Interval` mengacu ke satu run dan satu sesi, mencatat fase, waktu monoton awal dan akhir, batas jaringan per arah, RTT tambahan, kehilangan, jitter dan perubahan urutan. Simpan sampel 0023, observasi peer dan proses menurut interval. Tanpa sumber, catat `Unavailable` dan alasan.

Usulan beban awal yang dapat diulang adalah video sintetis 1280 × 720 pada 30 fps, H.264, satu keyframe tiap dua detik, Opus tiap 20 ms dan satu ping bernomor per detik. Mulai satu sesi, ulangi dua sesi sebagai eksperimen terpisah. Gunakan pemanasan 10 detik lalu tiga interval 30 detik, minimal tiga pengulangan per konfigurasi. Catat penyimpangan. Angka ini adalah parameter eksperimen.

| Skenario | Awal | Gangguan | Pemulihan |
|---|---|---|---|
| Dasar | LAN tanpa gangguan buatan | Tetap | Tetap |
| Kehilangan | Sama dengan dasar | Tambahkan kehilangan acak 3 persen arah media dan RTT tambahan total 80 ms terbagi rata dua arah | Hapus gangguan |
| Perubahan kapasitas | Batasi arah media 20 Mbps | Turunkan ke 4 Mbps | Naikkan ke 15 Mbps |

### Definisi metrik

| Metrik | Sumber dan perhitungan |
|---|---|
| Video | Hitung gambar sumber unik yang ditampilkan dibagi durasi detik. Laporkan juga gambar didekode dan selisih waktu antartampilan dalam ms bila tersedia. Hitung nomor gambar yang hilang hanya dalam rentang berpenanda lengkap |
| Laju keluar | `8 × selisih video_bytes_sent / detik` dalam bit/detik. Laporkan subtotal RTX dan audio terpisah menurut 0023, tanpa menghitung RTX dua kali |
| Latensi pesan | Selisih monoton pengirim sejak pemanggilan kirim hingga balasan dengan nomor sama, dalam ms. Laporkan jumlah ditolak, diterima antrean, dibalas, terlambat, duplikat dan tak terjawab. Gunakan batas observasi usulan 5 detik per ping dan masa tunggu akhir 5 detik. Balasan terlambat dicatat terpisah |
| Kehilangan dan pemulihan | Bedakan kehilangan yang disuntikkan, laporan peer dan pembuangan lokal. Hitung rasio hilang dari nomor unik yang tidak tiba terhadap nomor unik terkirim di pengamatan yang sama. Catat apakah RTX atau keyframe menyusul. Ukur dari akhir gangguan sampai gambar baru pertama tampil pada jam penerima yang sama |
| CPU dan memori | Sebut alat dan proses. Usulan sampel per detik. CPU = 100 × selisih waktu CPU proses / selisih waktu nyata, sehingga satu inti penuh bernilai 100 persen. Catat memori residen awal, puncak dan akhir dalam MiB, termasuk baseline setelah tutup |

Gunakan sampel terurut dan peringkat `ceil(p × n)` mulai dari 1 untuk p50, p95 dan p99 per run. Catat `n` dan nilai mentah. Tidak ada persentil bila `n=0`. Pisahkan hasil pemanasan dari interval utama. Untuk jeda satu arah lintas mesin, sertakan cara penyelarasan dan galat jam. Tanpa itu laporkan hanya selisih pada satu jam. Kaitkan batas fase dengan penanda pada penerima agar waktu pemulihan dapat dihitung. Bila gambar tidak kembali, laporkan lama observasi tanpa pemulihan.

### Pencocokan kehilangan

Dalam uji dengan dua titik pengamatan paket, simpan metadata minimal dari pengirim dan peer terkendali. Kunci paket asli adalah `run_id`, sesi, SSRC video dan nomor RTP yang diperluas dengan penghitung putaran 16 bit. Hubungkan RTX ke SSRC asal melalui FID dan OSN 0010 pada peer setelah proteksi dibuka. Bila beberapa generasi mungkin cocok, tandai tak tersedia dan hindari tebakan. Jangan simpan muatan.

Masukkan paket ke interval berdasarkan waktu kirim asli. Beri waktu observasi 5 detik setelah akhir interval dengan penanda fase yang sama di kedua titik. Laporkan kehilangan asli sebagai jumlah paket tanpa kedatangan asli dibagi jumlah kiriman asli unik. Kehilangan tersisa memakai jumlah paket tanpa kedatangan asli maupun RTX. Catat duplikat dan kedatangan lewat batas terpisah. Bila hanya ada statistik agregat 0023 atau browser, penyebut nol, atau identitas tidak dapat dipasangkan, laporkan `Unavailable` untuk rasio tersebut. Statistik kehilangan yang dilaporkan browser tetap boleh ditampilkan dengan sumbernya.

### Penilaian

Pasangkan revisi dengan beban, alat, seed, platform, jumlah sesi dan jenis peer identik. Tandai perubahan lain sebagai faktor pembaur. Sajikan setiap pengulangan, median antarulangan dan rentang, serta kegagalan. Jangan menggabungkan waktu satu arah dengan RTT. Simpan hanya pengenal uji, waktu dan angka lokal. Tidak ada telemetri eksternal, isi input, alamat pribadi atau kunci.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-4 | Ulangi beban sama pada dua revisi. Ganti peer nyata dengan simulasi pada satu rekaman pembanding. | Perbandingan kedua dipisahkan. Tidak ada gabungan hasil dari jenis bukti berbeda. |
| AC-2 | Dalam 10 detik, amati 280 gambar dan selisih 5.000.000 byte video termasuk RTX. Terima 9 dari 10 ping. | Hasil 28 fps, 4 Mbps dan sembilan sampel RTT. Satu pesan tak terjawab tetap terlihat. |
| AC-2, AC-3, AC-4 | Akhiri gangguan pada detik 60 dan tampilkan gambar baru pada 60,25 di jam sama. Ukur 12 detik CPU selama 10 detik. | Pemulihan 250 ms, CPU 120 persen. Tanpa penanda atau sampel memori, nilai terkait tidak tersedia. |
| AC-1, AC-5 | Putuskan satu percobaan sebelum selesai dan periksa artefak lokal. | Kegagalan serta kondisi tetap tercatat. Tidak ada nilai pengganti nol atau klaim target dari benchmark asal. |
| AC-2, AC-4 | Amati 100 kiriman asli, 97 tiba langsung dan dua lagi pulih lewat RTX sebelum batas. Ulangi hanya dengan total 0023. | Kehilangan asli 3 persen dan tersisa 1 persen. Tanpa pasangan paket kedua rasio `Unavailable`. |

## Build plan

1. Tentukan satu rekaman lengkap dan cocokkan rumus dengan angka yang diketahui. (AC-1, AC-2)
2. Jalankan tiga profil dengan penanda fase, pengamatan peer dan sampel proses. (AC-2, AC-3, AC-4)
3. Bandingkan pengulangan berpasangan, periksa data hilang dan batas privasi laporan. (AC-1, AC-4, AC-5)

## Consequences

Prosedur lebih mahal daripada satu percobaan singkat. **Perbedaan dari benchmark asal** terletak pada beban awal dan pemisahan bukti, sehingga angka publik asal tidak menjadi ambang lulus. Kriteria penerimaan menguji keterulangan dan ketepatan laporan.

## References

[Plan 5](../plan/05-pengujian.md) · [Pengukuran upstream](../../tailrtc/README.md#L37) · [Simulasi LAN dan WAN](../../tailrtc/tests/test_bwe.c#L1143) · [Kelangsungan pesan](../../tailrtc/tests/sctp/liveness.c#L3) · [Peer lokal](../../tailrtc/tests/test_session.c#L3) · [Perubahan jalur](../../tailrtc/tests/test_session_dualstack.c#L574)

[W3C WebRTC Statistics](https://www.w3.org/TR/webrtc-stats/) · [RFC 3550](https://datatracker.ietf.org/doc/html/rfc3550) · [RFC 8836](https://datatracker.ietf.org/doc/html/rfc8836)

Terkait dengan [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0012 · Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [0017 · Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md) · [0024 · Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md) · [0025 · Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md).
