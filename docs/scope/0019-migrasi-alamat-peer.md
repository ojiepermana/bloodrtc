# 0019. Migrasi alamat peer · in-progress

[Indeks scope](index.md) · Jangkauan jaringan · Fase 7. Jaringan

Nominasi bisa bersaing sebelum DTLS selesai atau mengubah jalur setelah sesi aktif. Satu peer dapat berpindah alamat maupun keluarga IP tanpa mengganti identitas sesi. Calon tujuan perlu dibedakan dari tujuan aktif.

**Done when:** Media mencapai tujuan baru sesudah perpindahan yang sah. Balasan lama dan paket dari calon yang belum terverifikasi tidak mengambil alih sesi. Penolakan calon saja tidak memutus peer aktif.

## Tahapan

* [x] Rancang (spec) · `/architect Migrasi alamat peer`
* [ ] Kembangkan · `/develop Migrasi alamat peer`
    * [ ] Pilih calon terverifikasi sebelum pertukaran DTLS dan pertahankan tujuan selama pertukaran. (AC-1, AC-3)
    * [ ] Alihkan tujuan setelah pemeriksaan balik baru tanpa memutus media atau kanal pesan. (AC-2, AC-4)
    * [ ] Singkirkan calon yang ditolak dan abaikan balasan lama saat alamat dipakai kembali. (AC-3)
* [ ] Verifikasi · `/check verify Migrasi alamat peer`
* [ ] Uji · `/test Migrasi alamat peer`

[Spesifikasi 0019](../specs/0019-migrasi-alamat-peer.md)

[Sebelumnya 0018. IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · [Berikutnya 0020. Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md)
