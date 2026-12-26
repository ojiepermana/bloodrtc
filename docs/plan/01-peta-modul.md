# 1. Peta modul dan dependensi

[Indeks plan](README.md) · [Berikutnya, sesi dan transport](02-sesi-dan-transport.md)

## Batas mesin C

[Header publik](../../tailrtc/include/tailrtc.h#L11) mewakili sesi dengan tipe `tailrtc_t`. Aplikasi memasok SDP dari peer, alamat IP lokal, frame hasil encoding H.264 atau H.265, paket Opus, waktu tangkap, dan pesan. Mesin menghasilkan jawaban SDP, mengelola lalu lintas UDP, dan memberi tahu aplikasi melalui callback serta statistik.

Di sisi aplikasi masih ada pekerjaan untuk membawa SDP ke peer, memperoleh alamat lokal, menangkap layar, mengatur encoder, serta menafsirkan pesan sebagai input desktop atau isi papan klip. Nama seperti VideoToolbox, WMF, NVENC, VA-API, AudioToolbox, dan TailOpus muncul dalam [gambaran proyek asal](../../tailrtc/README.md#L9). [Target pustaka C](../../tailrtc/CMakeLists.txt#L70) menerima hasil encoding melalui [frame video](../../tailrtc/include/tailrtc.h#L32) dan [paket audio](../../tailrtc/include/tailrtc.h#L155). Daftar tautan pustakanya tidak memuat encoder tersebut.

## Hubungan saat sesi berjalan

Panah menunjukkan perpindahan data atau pengaruh satu keputusan terhadap langkah berikutnya. Semua jalur jaringan memakai soket sesi yang sama.

```mermaid
flowchart TD
    Host["Aplikasi desktop"] -->|Offer dan IP lokal| SDP["SDP dan konfigurasi sesi"]
    SDP -->|Answer| Host
    SDP -->|Kandidat dan kredensial| ICE["ICE dan STUN"]
    SDP -->|Peran dan fingerprint| DTLS["DTLS"]
    ICE -->|Peer aktif| DTLS
    SDP -->|Codec, PT dan ekstensi| Video["Pemaket RTP video"]
    Host -->|Frame| Video
    Video --> Slab["Slab dan pacer video"]
    Slab --> SRTP["SRTP dan SRTCP"]
    Host -->|Paket Opus| Ring["Antrean audio"]
    Ring --> Audio["Pemaket RTP audio"]
    SDP -->|PT audio| Audio
    Audio --> SRTP
    DTLS -->|Kunci media| SRTP
    Host <-->|Pesan dan callback| SCTP["SCTP dan DCEP"]
    SCTP <-->|Data aplikasi| DTLS
    ICE <--> UDP["Soket UDP dan utas I/O"]
    DTLS <--> UDP
    SRTP <--> UDP
    SRTP -->|RTCP masuk| RTCP["Laporan dan umpan balik"]
    RTCP -->|NACK| RTX["Riwayat RTP dan RTX"]
    RTX --> SRTP
    RTCP -->|TWCC dan RTT| BWE["Estimasi bandwidth"]
    BWE -->|Laju pengiriman video| Slab
    BWE -->|Target bitrate| Host
    RTCP -->|PLI dan FIR| Host
```

## Panduan membaca kode

[CMake](../../tailrtc/CMakeLists.txt#L70) memuat 14 berkas C bersama, satu dari dua implementasi DTLS, dan dua berkas tambahan pada kombinasi platform tertentu. Fungsi yang dirangkum dalam satu baris di README asal kini tersebar di beberapa berkas.

| Bagian | Titik masuk sumber | Hubungan yang perlu diikuti |
| --- | --- | --- |
| Sesi | [tailrtc.c](../../tailrtc/src/tailrtc.c#L193), [tailrtc_internal.h](../../tailrtc/src/tailrtc_internal.h#L499) | `tailrtc_create` mengalokasikan sesi. `tailrtc_handle_offer` menyatukan SDP, pengirim RTP, DTLS, SCTP opsional, dan utas I/O. |
| Negosiasi | [sdp.c](../../tailrtc/src/sdp.c#L319), [sdp_answer.c](../../tailrtc/src/sdp_answer.c#L235) | `tailrtc_sdp_offer_t` menyimpan pilihan peer. Generator menggabungkannya dengan alamat, port, identitas, dan keputusan penerimaan lokal. |
| Jaringan | [ice_stun.c](../../tailrtc/src/ice_stun.c#L41), [tailrtc_transport.c](../../tailrtc/src/tailrtc_transport.c#L595) | Yang pertama mengenali jenis paket dan memproses pesan STUN. Yang kedua memilih alamat, mengatur waktu, meneruskan paket, dan memanggil aplikasi. |
| Identitas dan proteksi | [dtls.c](../../tailrtc/src/dtls.c#L404) atau [dtls_openssl.c](../../tailrtc/src/dtls_openssl.c#L296), [srtp_wrap.c](../../tailrtc/src/srtp_wrap.c#L547) | Hasil negosiasi DTLS memasok kunci SRTP. DataChannel terus memakai DTLS untuk muatan aplikasi. |
| Fungsi kriptografi bersama | [tailrtc_crypto.c](../../tailrtc/src/tailrtc_crypto.c#L72) | Sumber bilangan acak, pembersihan data sensitif, dan HMAC dipakai antara lain oleh sesi, STUN, serta cookie SCTP. |
| Produksi paket | [tailrtc_send.c](../../tailrtc/src/tailrtc_send.c#L33), [rtp_rtcp.c](../../tailrtc/src/rtp_rtcp.c#L377), [slab.c](../../tailrtc/src/slab.c#L15) | Pemanggil mengantrekan audio atau mengisi slot RTP video. Fungsi RTP juga menyusun RTX, membuat Sender Report, dan mengurai RTCP. |
| Pengiriman media | [tailrtc_media.c](../../tailrtc/src/tailrtc_media.c#L505) | Pemroses antrean mengatur laju, menyimpan riwayat, melindungi paket, dan memberi tahu loop I/O kapan soket perlu dicoba lagi. |
| Estimasi bandwidth | [bwe.c](../../tailrtc/src/bwe.c#L431), [tailrtc_bwe.h](../../tailrtc/src/tailrtc_bwe.h#L7) | Memadukan riwayat kirim dengan laporan penerima. Empat berkas di [src/bwe](../../tailrtc/src/bwe/) memuat logika yang ikut dikompilasi lewat `#include`. |
| Pesan | [sctp.c](../../tailrtc/src/sctp.c#L233), [sctp_data.c](../../tailrtc/src/sctp_data.c#L265), [sctp_internal.h](../../tailrtc/src/sctp_internal.h#L96) | Pembentukan asosiasi, timer, dan antrean pengguna bertemu dengan pemecahan pesan, pengurutan, konfirmasi, dan pemilihan kanal DCEP. |

## Siapa yang menyimpan dan mengubah data

| Tempat | Penulis dan pembaca | Implikasi untuk telaah |
| --- | --- | --- |
| [Konfigurasi dan identitas](../../tailrtc/src/tailrtc.c#L218) | `tailrtc_create` menyalin struktur konfigurasi, termasuk pointer `user_data`. Callback berjalan dari jalur I/O. | Umur data milik aplikasi perlu ditelusuri sampai callback terakhir, termasuk ketika callback memicu penghapusan sesi. |
| [Pengirim dan antrean](../../tailrtc/src/tailrtc_internal.h#L547) | `send_lock` menyelaraskan pemaketan video dan akses jam. Produsen audio memakai `audio_lock`. Indeks atomik menerbitkan slot ke konsumen I/O. | Penyimpanan melingkar dengan indeks atomik hanya satu bagian dari pengiriman. Jalur produsen masih memakai mutex. |
| [Transport dan statistik](../../tailrtc/src/tailrtc.c#L743) | Utas I/O memelihara peer, riwayat RTX, BWE, dan anggaran kirim. Pembacaan statistik menggabungkan nilai atomik, status SCTP, dan kelompok data di bawah `stats_lock`. | Angka dalam satu pemanggilan dapat berasal dari saat yang sedikit berbeda. |
| [Antrean SCTP](../../tailrtc/src/sctp_internal.h#L144) | `tx_msg_lock` melindungi pesan dari aplikasi. Utas I/O mengelola fragmen yang belum dikonfirmasi dan perakitan pesan masuk. | Kapasitas antrean pesan, ruang byte, dan ruang fragmen dapat habis secara terpisah. |

## Dependensi build acuan

* **Pustaka statis C11.** [CMake 3.16 atau lebih baru](../../tailrtc/CMakeLists.txt#L1) memilih backend lewat `TAILRTC_CRYPTO_BACKEND`. Opsi `TAILRTC_BUILD_TESTS` aktif secara bawaan. Sanitizer dan `TAILRTC_DTLS_SERVER_ONLY` tersedia sebagai opsi terpisah.
* **Mbed TLS.** Pilihan bawaan menautkan pustaka TLS, X.509, dan crypto. [Pencarian prefiks](../../tailrtc/CMakeLists.txt#L14) mempertimbangkan `TAILRTC_MBEDTLS_PREFIX`, direktori lokal, dan Homebrew. [Skrip shell](../../tailrtc/scripts/build_mbedtls_min.sh#L9) dan [PowerShell](../../tailrtc/scripts/build_mbedtls_min.ps1#L19) memakai versi 3.6.4 untuk build minimal. [Konfigurasi minimal](../../tailrtc/third_party/mbedtls_tailrtc_config.h#L19) memilih operasi yang dialihkan ke sistem operasi. Versi skrip ini tidak otomatis berlaku pada instalasi sistem.
* **OpenSSL.** [Cabang alternatif](../../tailrtc/CMakeLists.txt#L12) mencari OpenSSL 3.0 atau lebih baru dan menautkan `OpenSSL::SSL` serta `OpenSSL::Crypto`. Definisi `TAILRTC_CRYPTO_OPENSSL` juga memengaruhi fungsi bersama, SRTP, dan beberapa bagian tes. Membandingkan berkas DTLS saja belum mencakup perbedaan backend.

| Lingkungan C | Abstraksi sistem dan pustaka | Cabang tambahan pada Mbed TLS |
| --- | --- | --- |
| Apple | pthread, Security, CoreFoundation, pipa untuk membangunkan utas | [apple_alt.c](../../tailrtc/src/apple_alt.c), CommonCrypto, Security, [header ALT](../../tailrtc/third_party/apple_alt/), serta [ecp_p256_alt.c](../../tailrtc/src/crypto/ecp_p256_alt.c) |
| Windows | Winsock, `ws2_32`, `bcrypt`, utas Win32 dan soket lokal untuk membangunkan utas | [cng_alt.c](../../tailrtc/src/cng_alt.c), [header ALT](../../tailrtc/third_party/cng_alt/), serta berkas P-256 yang sama |
| Unix selain Apple | pthread dan `m`, pipa, `poll` atau `select` | [Cabang Linux](../../tailrtc/src/tailrtc_crypto.c#L23) memakai `getrandom` dan mencoba `/dev/urandom` pada `ENOSYS`. Nama kondisi CMake yang luas belum membuktikan portabilitas ke setiap Unix. |

Rujukan silang ada di [pemilihan sumber](../../tailrtc/CMakeLists.txt#L86), [pustaka sistem](../../tailrtc/CMakeLists.txt#L141), [abstraksi platform](../../tailrtc/src/tailrtc_platform.h), dan [mekanisme tunggu](../../tailrtc/src/tailrtc_transport.c#L423). Catatan atribusi ada di [LICENSE](../../LICENSE) dan [THIRD_PARTY_LICENSES.md](../../THIRD_PARTY_LICENSES.md). Daftar pemberitahuan pihak ketiga juga mencakup komponen aplikasi induk.

## Posisi prototipe Blood

[`main.blood`](../../main.blood) memakai [`rtp_rtcp.blood`](../../rtp_rtcp.blood) untuk demo. Tiga fungsi publik prototipe menghitung panjang header, mengemas dua batas 12 bit, dan memperbarui batas dari RTT dasar. Pembanding terdekat adalah [fungsi pengirim RTP C](../../tailrtc/src/rtp_rtcp.c#L23). [Kebijakan sesi](../../tailrtc/src/tailrtc_media.c#L98) juga mempertimbangkan audio dan kondisi jaringan. Perbedaan lapisan ini menjelaskan mengapa hasil demo belum menggambarkan satu sesi.
