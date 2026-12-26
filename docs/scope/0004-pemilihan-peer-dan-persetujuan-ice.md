# 0004. Pemilihan peer dan persetujuan ICE · in-progress

[Indeks scope](index.md) · Sesi dan transport · Fase 2. Kendali sesi

ICE memilih alamat tujuan melalui pemeriksaan STUN dua arah. Pengirim memeriksa kredensial, integritas pesan dan asal balasan. Peer memilih jalur (nominasi), sementara pengirim berperan sebagai `controlled`. Keterjangkauan awal dan izin untuk terus mengirim dinilai terpisah.

**Done when:** Jalur bisa terbentuk sebelum nominasi. Balasan yang tidak cocok dengan transaksi atau asalnya tidak memperpanjang izin. Penolakan 403 terautentikasi dari peer aktif atau izin yang kedaluwarsa menghentikan pengiriman media dan pesan.

## Tahapan

* [x] Rancang (spec) · `/architect Pemilihan peer dan persetujuan ICE`
* [ ] Kembangkan · `/develop Pemilihan peer dan persetujuan ICE`
    * [ ] Pilih jalur awal dan ukur RTT melalui pemeriksaan balik yang sah. (AC-1, AC-2)
    * [ ] Cocokkan balasan dengan transaksi dan tujuan. Abaikan balasan lama atau berulang. (AC-2, AC-4)
    * [ ] Hentikan kiriman saat izin aktif dicabut atau kedaluwarsa. Pisahkan penolakan calon dari putusnya sesi. (AC-3, AC-4)
* [ ] Verifikasi · `/check verify Pemilihan peer dan persetujuan ICE`
* [ ] Uji · `/test Pemilihan peer dan persetujuan ICE`

[Spesifikasi 0004](../specs/0004-pemilihan-peer-dan-persetujuan-ice.md)

[Sebelumnya 0003. Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) · [Berikutnya 0005. Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md)
