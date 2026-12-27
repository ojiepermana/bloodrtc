# 0005. Identitas peer dan proteksi transport · in-progress · GA

[Indeks scope](index.md) · Sesi dan transport · Fase 2. Kendali sesi

Peran klien atau server DTLS mengikuti penawaran. Sesi memakai identitas sementara dan memeriksa sidik sertifikat SHA-256 dari SDP. DTLS melindungi data, SRTP melindungi media, dan SRTCP melindungi laporan kontrol.

**Done when:** Kedua peran dapat membentuk sesi terlindungi, termasuk saat pertukaran awal terfragmentasi atau perlu diulang. Identitas atau profil yang tidak cocok menggagalkan koneksi. Paket kontrol palsu atau yang diputar ulang tidak memengaruhi sesi.

## Tahapan

* [x] Rancang (spec) · `/architect Identitas peer dan proteksi transport`
* [x] Kembangkan · `/develop Identitas peer dan proteksi transport`
    * [x] Lindungi media, laporan kontrol dan pesan pada kedua peran DTLS. (AC-1, AC-3)
    * [x] Pulihkan fragmen yang hilang. Wajibkan sertifikat peer yang cocok, profil yang disepakati dan pemasangan kunci yang berhasil sebelum koneksi aktif. (AC-1, AC-2)
    * [x] Pisahkan proteksi tiap arah dan sumber. Tolak paket kontrol rusak atau berulang tanpa efek pada sesi. (AC-3, AC-4)
* [x] Verifikasi · `/check verify Identitas peer dan proteksi transport`
* [x] Uji · `/test Identitas peer dan proteksi transport`
* [x] Tinjau secara independen · `/check review Identitas peer dan proteksi transport`
* [ ] Dokumentasikan · `/document Identitas peer dan proteksi transport`

[Spesifikasi 0005](../specs/0005-identitas-peer-dan-proteksi-transport.md)

[Sebelumnya 0004. Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [Berikutnya 0006. Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md)
