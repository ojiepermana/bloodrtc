# 0029. Koneksi IPv4 terlindungi untuk Receiver · planned · GA

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Receiver memilih jalur ke pengirim, memeriksa identitas lawan dan mempertahankan persetujuan selama sesi. Kedua sisi tetap dapat menutup sesi pada setiap fase.

**Done when:** Dua proses Blood saling terhubung melalui loopback setelah nominasi ICE, verifikasi sidik sertifikat dan pemasangan proteksi. Kegagalan identitas, habisnya persetujuan atau penutupan saat negosiasi menghentikan pengiriman, melepaskan port dan menghasilkan satu akhir sesi.

## Batas dan bukti

Peran pemilih jalur ICE terpisah dari peran klien DTLS. Buktikan kedua arah proteksi dengan paket uji sah. Tolak media sebelum siap, paket dari alamat lain, paket rusak serta paket yang diputar ulang. Pertahankan perilaku pengirim lama.

Bertumpu pada [0028](0028-tawaran-sdp-dan-jawaban-receiver.md).

## Tahapan

* [ ] Rancang (spec) · `/architect Koneksi IPv4 terlindungi untuk Receiver`

[Sebelumnya 0028](0028-tawaran-sdp-dan-jawaban-receiver.md) · [Berikutnya 0030](0030-kanal-input-dibuka-oleh-viewer.md)
