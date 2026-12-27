# 0003. Jawaban SDP untuk beberapa bagian media · done

[Indeks scope](index.md) · Sesi dan transport · Fase 2. Kendali sesi

Satu jawaban SDP menyatukan video, audio opsional dan DataChannel opsional pada satu transport (BUNDLE). Identitas bagian media (MID), urutan grup, posisi bagian dalam tawaran dan arah pengiriman menentukan apa yang dapat dipakai.

**Done when:** Jawaban mempertahankan posisi tiap bagian, termasuk yang ditolak, dan urutan MID yang diterima dalam grup. Browser mengenali bagian `bundle-only` yang tetap aktif. Kiriman mengikuti arah, jenis muatan (PT) dan ekstensi yang disepakati.

## Tahapan

* [x] Rancang (spec) · `/architect Jawaban SDP untuk beberapa bagian media`
* [x] Kembangkan · `/develop Jawaban SDP untuk beberapa bagian media`
    * [x] Pertahankan posisi bagian media dan urutan MID dalam BUNDLE saat menyusun jawaban. (AC-1, AC-2)
    * [x] Gunakan arah, PT dan ekstensi hasil negosiasi sejak paket pertama. (AC-3)
    * [x] Bedakan penolakan satu bagian dari kegagalan seluruh tawaran. Izinkan percobaan ulang. (AC-1, AC-4)
* [x] Verifikasi · `/check verify Jawaban SDP untuk beberapa bagian media`
* [x] Uji · `/test Jawaban SDP untuk beberapa bagian media`

[Spesifikasi 0003](../specs/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [API SDP](../../sdp.blood) · [Verifikasi](0003-jawaban-sdp-untuk-beberapa-bagian-media/development-report.md) · [Ulasan](0003-jawaban-sdp-untuk-beberapa-bagian-media/review-report.md) · [Hasil uji](0003-jawaban-sdp-untuk-beberapa-bagian-media/test-report.md)

[Sebelumnya 0002. Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [Berikutnya 0004. Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md)
