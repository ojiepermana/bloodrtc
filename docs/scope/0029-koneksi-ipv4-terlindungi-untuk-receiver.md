# 0029. Koneksi IPv4 terlindungi untuk Receiver · GA

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Receiver memilih jalur ke pengirim, memeriksa identitas lawan dan mempertahankan persetujuan selama sesi. Kedua sisi tetap dapat menutup sesi pada setiap fase.

**Done when:** Dua proses Blood saling terhubung melalui loopback setelah nominasi ICE, verifikasi sidik sertifikat dan pemasangan proteksi. Kegagalan identitas, habisnya persetujuan atau penutupan saat negosiasi menghentikan pengiriman, melepaskan port dan menghasilkan satu akhir sesi.

## Batas dan bukti

Peran pemilih jalur ICE terpisah dari peran klien DTLS. Buktikan kedua arah proteksi dengan paket uji sah. Tolak media sebelum siap, paket dari alamat lain, paket rusak serta paket yang diputar ulang. Pertahankan perilaku pengirim lama.

Bertumpu pada [0028](0028-tawaran-sdp-dan-jawaban-receiver.md).

## Tahapan

* [x] Rancang (spec) · `/architect Koneksi IPv4 terlindungi untuk Receiver`
* [x] Kembangkan transport Receiver (AC-1 sampai AC-5)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS
* [x] Dokumentasikan API dan perubahan

[Spesifikasi](../specs/0029-koneksi-ipv4-terlindungi-untuk-receiver.md) · [Hasil](0029-koneksi-ipv4-terlindungi-untuk-receiver/final-report.md)

[Sebelumnya 0028](0028-tawaran-sdp-dan-jawaban-receiver.md) · [Berikutnya 0030](0030-kanal-input-dibuka-oleh-viewer.md)
