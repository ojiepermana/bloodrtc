# 0012. Estimasi bandwidth dan batas bitrate

**Date**: 2026-12-26

**Status**: Proposed

[Indeks spesifikasi](index.md) · [Scope 0012](../scope/0012-estimasi-bandwidth-dan-batas-bitrate.md) · Beta

## Summary

Pengirim memperkirakan laju video dari waktu pengiriman dan laporan kedatangan paket (TWCC). Batas aplikasi tetap berlaku ketika laporan belum ada atau target berubah karena antrean.

## Context

Nomor TWCC mengikuti transport video dan RTX. Nomor RTP dipakai terpisah untuk NACK. Laporan dapat tiba setelah riwayat berputar atau hanya mencakup sebagian nomor yang pernah dilaporkan.

## Requirements

Sebagai pengendali encoder, saya ingin menerima target bit per detik yang bisa ditindaklanjuti serta mengubah batasnya saat sesi berlangsung.

* **AC-1** Batas sebelum dan selama sesi membatasi target, termasuk tanpa laporan TWCC. Perubahan batas yang mengubah target terlihat melalui callback dan statistik.
* **AC-2** RTT dari pemeriksaan balik ICE dapat menaikkan target sebelum callback koneksi. Frame yang melampaui kapasitas total dapat menurunkannya hingga batas minimum.
* **AC-3** Setiap kiriman sukses bernomor dipasangkan paling banyak sekali dengan umpan balik. Laporan rusak tidak mengubah keadaan estimator.
* **AC-4** Penundaan yang bertambah atau kehilangan berkelanjutan menekan target. Jalur pulih dapat menaikkan target dalam batas aplikasi. Tanpa TWCC video tetap berjalan.

## Options considered

* **Target tetap dengan batas manual** mudah direproduksi, tetapi tidak menanggapi penumpukan jaringan.
* **Estimator gabungan seperti BWE TailRTC** dapat menanggapi penundaan dan kehilangan berbeda. Ia memerlukan riwayat dan pengujian waktu terkontrol.

## Decision

Gunakan hasil yang lebih rendah dari kendali penundaan dan kehilangan sebagai dasar, lalu terapkan koreksi kemacetan dan batas aplikasi. Pertahankan uji perilaku `test_bwe` sebagai pembanding. Format TWCC mengacu pada draf ekstensi, terpisah dari kebijakan estimator.

## Rationale

Satu laporan yang hilang belum tentu berarti seluruh paket hilang. Menggabungkan catatan waktu lokal dengan status peer mencegah pengurangan ganda ketika laporan tumpang tindih.

## Feature design

### Kontrak nilai

| Masukan | Hasil dan waktu penerapan |
|---|---|
| `Config` dan `set_bitrate_limits(min_bps: u32, max_bps: u32)` | Bawaan 300.000 dan 25.000.000. Nol saat perubahan mempertahankan sisi lama. Pasangan diambil sekaligus, maksimum di bawah minimum dinormalkan ke minimum seperti C. Hasil `()` setelah perubahan diterima, `Closed` saat ditutup |
| `answer` | Mulai dari 4.000.000 dibatasi pasangan efektif. Target penundaan mulai pada nilai itu, target kehilangan pada maksimum. Baca perubahan berikutnya pada putaran I/O sebelum mengatur laju |
| RTT positif pertama dari selisih monoton kirim dan terima STUN aktif terverifikasi 0004, sebelum tren atau beban berlebih | Di bawah 15 ms gunakan 12 Mbps, atau 18 Mbps jika maksimum minimal 30 Mbps. Mulai 15 sampai kurang dari 20 ms gunakan 10 Mbps. Mulai 20 ms tidak ada kenaikan. Terapkan sekali saat aktivasi 0005 bila menaikkan target penundaan, lalu batasi kembali. Tanpa sampel positif pertahankan target awal |
| `FrameTooLarge` dari 0011 | Satu penanda per putaran. Turunkan target menjadi `max(min, floor(3 × target / 4))` dan turunkan kedua target internal bila lebih besar. `QueueFull` saja tidak memicu aturan ini |
| `TargetBitrate(bps: u32)` dan `stats()` | Pemilik I/O mencatat nilai baru sebelum callback. Perubahan akibat batas, kenaikan awal atau frame berlebih diberitahukan saat diterapkan. Untuk TWCC beri tahu jika selisih minimal 5 persen dari nilai terakhir atau target berubah dan sudah 200 ms sejak pemberitahuan, termasuk perubahan pertama tanpa riwayat waktu |

### Pengolahan laporan

1. ID ekstensi sah memberi nomor `u16` yang sama ruang urutnya untuk video dan RTX. Simpan nomor beserta generasi, waktu monoton mikrodetik, panjang UDP dan penanda RTX hanya saat sukses. Gunakan riwayat 4.096 dan jendela pelaporan 16.384 posisi sebagai nilai awal. Menerima laporan memerlukan ID dan `transport-cc` yang disepakati.
2. Setelah SRTCP sah, periksa jumlah status 1 sampai 4.096, panjang rangkaian atau vektor, seluruh delta dan padding sebelum perubahan. Delta kecil `u8` dan besar `i16` bernilai kelipatan 250 mikrodetik. Acuan waktu 24 bit memakai satuan 64 ms. Perluas dengan selisih bertanda modulo 2²⁴ terhadap acuan terakhir yang maju. Laporan lebih tua tidak memundurkan acuan. Perluas nomor `u16` terhadap nomor kirim terakhir dalam jendela 16.384, abaikan nomor masa depan dan generasi ambigu.
3. Perbarui laju bit terkirim dan terkonfirmasi dari ukuran serta waktu, tren selisih kedatangan per kelompok dan perubahan waktu tempuh satu arah. Hitung kehilangan dari status baru yang dapat dicocokkan. Gunakan jejak acuan [rate.h](../../tailrtc/src/bwe/rate.h), [trend.h](../../tailrtc/src/bwe/trend.h), [owd.h](../../tailrtc/src/bwe/owd.h) dan [loss.h](../../tailrtc/src/bwe/loss.h) untuk membandingkan arah respons. Pisahkan kenaikan antrean bertahap dari pergeseran rute dan jeda akibat encoder diam.
4. Saat beban berlebih bertahan dan laju terkonfirmasi tertinggal, kurangi target gabungan tanpa melanggar minimum. Perbarui `target_bitrate_bps` dan `available_outgoing_bitrate_bps` dari hasil akhir, lalu pasok pacer 0011 dan kondisi playout 0014. Tanpa TWCC, gunakan batas, RTT awal dan sinyal frame berlebih. Jangan menyimpulkan kehilangan dari ketiadaan laporan.

### Laporan yang saling menimpa

Bedakan keadaan `Unreported`, `Missing` dan `Received` per kiriman. Status 0 menandai kehilangan pertama. Status 1 dan 2 memberi waktu kedatangan. Status 3 pada acuan mengakui penerimaan serta byte tanpa memberi sampel waktu. Jangan menambahkan sampel kehilangan aktif untuk laporan hilang dengan usia kiriman 1.500 ms atau lebih. Penerimaan terlambat atas `Missing` mengoreksi kehilangan jika jendelanya masih terbuka dan menambahkan byte terkonfirmasi sekali. Laporan duplikat tidak menambah byte atau memicu kenaikan target. Bila detail 4.096 kiriman sudah tertimpa tetapi nomor masih diketahui dalam jendela pelaporan, hanya perbarui status jumlah paket sekali tanpa merekonstruksi ukuran atau waktu.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1, AC-2 | Mulai pada batas bawaan dan RTT 8 ms. Turunkan maksimum ke 6 Mbps lalu tolak frame 2.049 slot. | Target 4, 12, 6 lalu 4,5 Mbps. Callback awal boleh mendahului `Connected`. Batas baru berlaku untuk pacer. |
| AC-2 | Ulangi pada RTT 15 dan 20 ms dengan keadaan baru, lalu 8 ms dengan maksimum 30 Mbps. | Target berturut turut 10, 4 dan 18 Mbps. |
| AC-3 | Jalankan urutan 65.534, 65.535, 0, 1. Ulangi laporan parsial lalu potong delta terakhir di laporan berikutnya. | Tidak ada hitungan ganda. Keadaan setelah laporan rusak sama dengan sebelum, termasuk penanda sudah dilaporkan. |
| AC-3, AC-4 | Putar jejak penundaan, kehilangan, beban berlebih dan pemulihan dari `test_bwe`. Ulangi tanpa atribut umpan balik. | Target turun dari kondisi stabil pada kemacetan, pulih dalam batas pada jejak sehat. Tanpa laporan tidak ada penurunan karena kehilangan rekaan. |
| AC-2, AC-3 | Mulai tanpa sampel RTT positif. Beri delta kecil 200 dan delta besar bernilai negatif empat, lalu acuan waktu `0xffffff`, 0 dan satu laporan lama. | Target awal tetap 4 Mbps sebelum umpan balik. Delta setara 50 ms dan negatif 1 ms. Perputaran acuan maju 64 ms, laporan lama tidak menggandakan sampel. |
| AC-3 | Laporkan satu nomor hilang kemudian diterima dua kali dalam jendela yang sama. | Satu kehilangan dikoreksi dan byte kiriman diakui sekali. |

## Build plan

1. Terapkan batas dan callback pada video tanpa umpan balik, termasuk variasi RTT dan kapasitas. (AC-1, AC-2)
2. Cocokkan jejak paket asli dan RTX dengan laporan lengkap, terlambat dan cacat. (AC-3)
3. Bandingkan arah respons beberapa jejak jaringan dan pengaruhnya pada pacer. (AC-4)

## Consequences

Nilai awal dapat dibandingkan langsung dengan C. Koefisien internal lain dapat berubah selama skenario dan batas tetap terpenuhi. Estimasi dan target memakai sumber yang sama seperti acuan. Keduanya tidak mengukur kapasitas fisik sambungan secara langsung. **Perbedaan dari C** mencakup penerapan pasangan batas secara utuh agar pembaca serentak tidak menggabungkan dua pembaruan berbeda.

## References

[Plan 3](../plan/03-media-dan-umpan-balik.md) · [tailrtc_bwe_init](../../tailrtc/src/bwe.c#L14) · [tailrtc_bwe_on_initial_rtt](../../tailrtc/src/bwe.c#L73) · [tailrtc_bwe_on_twcc_feedback](../../tailrtc/src/bwe.c#L431) · [Penggabungan target](../../tailrtc/src/bwe.c#L668) · [Penurunan target](../../tailrtc/src/tailrtc_media.c#L733) · [Perputaran dan laporan rusak](../../tailrtc/tests/test_bwe.c#L351) · [RTT awal](../../tailrtc/tests/test_bwe.c#L905)

[Draf TWCC 01](https://datatracker.ietf.org/doc/html/draft-holmer-rmcat-transport-wide-cc-extensions-01) · [RFC 8836](https://datatracker.ietf.org/doc/html/rfc8836)

Terkait dengan [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0009 · Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) · [0010 · Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0014 · Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
