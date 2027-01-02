# 0028. Tawaran SDP dan jawaban Receiver

[Indeks scope](index.md) · [Plan 07](../plan/07-receiver-native-macos.md) · Fase 10. Sesi penerima IPv4

Viewer perlu menawarkan penerimaan satu video H.264 dan kanal data. Pengirim Blood yang ada tetap menjadi penjawab. Keduanya memakai satu transport IPv4.

**Done when:** Tawaran dari API Blood menghasilkan jawaban pengirim yang dapat diterapkan sekali pada sesi yang tepat. Kedua sisi menyepakati arah, BUNDLE, MID, tipe muatan, parameter H.264, ICE, peran DTLS dan batas SCTP. Jawaban yang menyimpang ditolak tanpa merusak keadaan sesi.

## Batas dan bukti

Aplikasi mengikat pertukaran SDP lengkap pada satu transaksi signaling lokal tepercaya. Uji dua tawaran berparameter sama dengan jawaban tertukar, jawaban dari sesi lama dan penolakan bagian wajib. Kecocokan parameter saja tidak membuktikan asal jawaban. Iklankan hanya fitur yang aktif pada pasangan uji. Tunda audio, HEVC dan kandidat susulan.

Bertumpu pada [0027](0027-workspace-streamly-rtc-dan-host.md).

## Tahapan

* [x] Rancang (spec) · `/architect Tawaran SDP dan jawaban Receiver`
* [x] Kembangkan transaksi dan validasi SDP (AC-1 sampai AC-4)
* [x] Verifikasi di macOS
* [x] Ulas seluruh diff secara independen
* [x] Uji akhir di macOS

[Spesifikasi](../specs/0028-tawaran-sdp-dan-jawaban-receiver.md) · [Hasil](0028-tawaran-sdp-dan-jawaban-receiver/final-report.md)

[Sebelumnya 0027](0027-workspace-streamly-rtc-dan-host.md) · [Berikutnya 0029](0029-koneksi-ipv4-terlindungi-untuk-receiver.md)
