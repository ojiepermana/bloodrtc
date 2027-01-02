# 5. Peta pengujian dan kekuatan bukti

[Indeks plan](README.md) · [DataChannel](04-datachannel.md) · [Berikutnya, risiko](06-risiko.md)

## Hasil pemeriksaan lokal

Dua program uji C sudah dijalankan dari sumber asli dengan Apple Clang 21.0.0 pada macOS arm64. Keduanya mencetak `PASS` dan keluar dengan kode 0. Kompilasi langsung memakai `-std=c11 -Wall -Wextra -Werror -Iinclude -Isrc` dari direktori `tailrtc`. Berkas hasil kompilasi ditempatkan di direktori sementara.

| Program | Berkas yang dikompilasi bersama | Batas kesimpulan |
| --- | --- | --- |
| `test_sdp` | `tests/test_sdp.c`, `src/sdp.c`, `src/sdp_answer.c` | Memeriksa penguraian penawaran dan pembentukan teks jawaban secara terpisah dari sesi. |
| `test_bwe` | `tests/test_bwe.c`, `src/bwe.c`, ditautkan dengan `-lm` | Memeriksa estimator menggunakan paket, waktu, dan kondisi jaringan yang dibuat oleh tes. |

Enam program lainnya dipetakan melalui pembacaan kode. CMake dan CTest tidak tersedia di `PATH` saat kajian. Perintah `openssl version` melaporkan LibreSSL 3.3.6, sementara [cabang OpenSSL](../../tailrtc/CMakeLists.txt#L12) mencari OpenSSL 3.0 atau lebih baru. Build lengkap, pengukuran kinerja, sanitizer, dan pengujian browser belum dijalankan.

## Delapan target yang didaftarkan CMake

Daftar di [`CMakeLists.txt`](../../tailrtc/CMakeLists.txt#L149) mengikat setiap nama target ke satu `main` beserta sumber tambahan. [Makro `CHECK`](../../tailrtc/tests/test_common.h#L7) menghentikan program ketika pemeriksaan gagal. Contoh loop [Debug dan Release di README asal](../../tailrtc/README.md#L55) hanya memanggil tujuh program dan melewatkan `test_session_dualstack`.

| Target dan status lokal | Pemeriksaan yang terlacak | Batas bukti |
| --- | --- | --- |
| [test_sdp](../../tailrtc/tests/test_sdp.c#L35) · Lulus | [Masukan tidak lengkap, mode H.264, kapasitas jawaban](../../tailrtc/tests/test_sdp.c#L83), [HEVC dan RTX](../../tailrtc/tests/test_sdp.c#L215), [BUNDLE, MID, dan batas pesan](../../tailrtc/tests/test_sdp.c#L449), [Opus](../../tailrtc/tests/test_sdp.c#L637), [Main10](../../tailrtc/tests/test_sdp.c#L715). | Pemeriksaan teks dapat memakai fingerprint contoh yang pendek. Penerimaan sertifikat berlangsung di lapisan lain. |
| [test_stun](../../tailrtc/tests/test_stun.c#L146) · Ditelaah | Pemisahan jenis paket, nama pengguna, [ID transaksi dan alamat asal](../../tailrtc/tests/test_stun.c#L308), integritas, [balasan 403](../../tailrtc/tests/test_stun.c#L414), [IPv6 dan IPv4 terpetakan](../../tailrtc/tests/test_stun.c#L458). | Memeriksa pengolahan pesan. Perubahan peer dan masa berlaku persetujuan ditangani oleh loop sesi. |
| [test_dtls_srtp](../../tailrtc/tests/test_dtls_srtp.c#L929) · Ditelaah | [Pertukaran DTLS lewat antrean](../../tailrtc/tests/test_dtls_srtp.c#L76), fingerprint tidak cocok, [ClientHello terfragmentasi](../../tailrtc/tests/test_dtls_srtp.c#L163), [pengiriman ulang](../../tailrtc/tests/test_dtls_srtp.c#L271), [vektor acuan SRTP](../../tailrtc/tests/test_dtls_srtp.c#L463), perlindungan RTP dan RTCP, urutan berputar, serta deteksi paket berulang. | Kedua ujung memakai backend build tersebut. [Satu pemeriksaan P-256](../../tailrtc/tests/test_dtls_srtp.c#L1023) hanya aktif di cabang Mbed TLS. |
| [test_rtp_packetizer](../../tailrtc/tests/test_rtp_packetizer.c#L727) · Ditelaah | [Slab dan perputaran indeks](../../tailrtc/tests/test_rtp_packetizer.c#L41), [NAL dan RTCP](../../tailrtc/tests/test_rtp_packetizer.c#L116), [TWCC, RTX, dan NACK](../../tailrtc/tests/test_rtp_packetizer.c#L286), [kapasitas dan pemulihan](../../tailrtc/tests/test_rtp_packetizer.c#L507), serta [media_clock.c](../../tailrtc/tests/media_clock.c#L43). | Sebagian pemeriksaan membangun [sesi buatan](../../tailrtc/tests/test_rtp_packetizer.c#L475). Paket yang berhasil dibuat belum membuktikan penerimaan di jaringan. |
| [test_bwe](../../tailrtc/tests/test_bwe.c#L1218) · Lulus | [Delta dan laporan terlambat](../../tailrtc/tests/test_bwe.c#L277), [perputaran nomor dan penolakan data tidak lengkap](../../tailrtc/tests/test_bwe.c#L351), [antrean atau pergantian rute](../../tailrtc/tests/test_bwe.c#L645), [RTT awal](../../tailrtc/tests/test_bwe.c#L905), [simulasi LAN dan WAN](../../tailrtc/tests/test_bwe.c#L1143). | Simulasi tidak melibatkan encoder langsung, penjadwal soket, atau laporan dari browser. |
| [test_sctp](../../tailrtc/tests/test_sctp.c#L501) · Ditelaah | [Cookie](../../tailrtc/tests/test_sctp.c#L59), [percobaan ulang, SACK, dan jendela nol](../../tailrtc/tests/test_sctp.c#L241), pesan kosong, pesan 80 KiB, [dua kanal dan FORWARD-TSN](../../tailrtc/tests/sctp/partial_reliability.c#L42), [100.000 putaran simulasi dan pemulihan dua arah](../../tailrtc/tests/sctp/liveness.c#L3). | [Antrean pengganti jaringan](../../tailrtc/tests/sctp/support.h#L55) dapat meniru operasi tulis yang tertahan. [Kasus batas pesan peer](../../tailrtc/tests/test_sctp.c#L409) juga membuat sesi untuk memeriksa batas dari SDP. |
| [test_session](../../tailrtc/tests/test_session.c#L489) · Ditelaah | Delapan skenario mencakup penutupan, keyframe dan RTX, [audio serta DataChannel](../../tailrtc/tests/session/audio.c#L47), [IPv6, Tailscale, Main10, dan filter kandidat](../../tailrtc/tests/session/negotiation.c#L36). | Menggunakan peer C lokal dan [alat bantu sesi](../../tailrtc/tests/session/support.h). Beberapa skenario hanya sampai negosiasi. |
| [test_session_dualstack](../../tailrtc/tests/test_session_dualstack.c#L763) · Ditelaah | [Nominasi bersaing](../../tailrtc/tests/test_session_dualstack.c#L425), [ClientHello sebelum verifikasi](../../tailrtc/tests/test_session_dualstack.c#L499), [balasan terlambat dan migrasi](../../tailrtc/tests/test_session_dualstack.c#L574), [delapan calon peer](../../tailrtc/tests/test_session_dualstack.c#L659), dan pemilihan alamat ketika DTLS sudah berjalan. | Mengandalkan soket lokal IPv4 dan IPv6. Satu skenario memeriksa kondisi kompilasi untuk peran klien DTLS. |

## Skenario lintas modul

Tiga penelusuran ini mempertemukan bukti dari beberapa berkas. Urutannya membantu membedakan persoalan negosiasi, pengiriman, dan pengamatan di penerima.

1. **Video hilang.** Mulai dari [pemasangan PT RTX di SDP](../../tailrtc/tests/test_sdp.c#L248), lalu [pemeriksaan nomor asli pada paket RTX](../../tailrtc/tests/test_rtp_packetizer.c#L348). Bandingkan [NACK yang berhasil dipenuhi](../../tailrtc/tests/test_session.c#L189) dengan [NACK setelah riwayat tertimpa](../../tailrtc/tests/test_session.c#L300). Kasus kedua memeriksa callback keyframe serta penghitung RTX.
2. **Audio muncul di tengah sesi.** [Pesan dua arah](../../tailrtc/tests/session/audio.c#L140) dipertukarkan sebelum renegosiasi. Sesudah itu tes memeriksa [PT, timestamp, dan isi paket audio pada peer](../../tailrtc/tests/session/audio.c#L253), kemudian [penonaktifan audio](../../tailrtc/tests/session/audio.c#L335). [Tes jam](../../tailrtc/tests/media_clock.c#L43) melengkapi gambaran efek audio pada video. Contoh ini belum memeriksa pertukaran pesan baru setelah renegosiasi.
3. **Alamat tujuan berubah.** Mulai dengan [kesetaraan alamat IPv4 dan bentuk terpetakannya](../../tailrtc/tests/test_stun.c#L523). Bandingkan [tes filter alamat lokal](../../tailrtc/tests/session/negotiation.c#L446) yang mengubah `is_dual_stack` secara langsung dengan [tes migrasi](../../tailrtc/tests/test_session_dualstack.c#L599) yang memeriksa di soket mana video tiba.

## Cara menilai hasil berikutnya

Untuk menilai referensi C secara utuh, prioritas pertama adalah mencocokkan daftar CTest dari build terpisah di luar salinan sumber dengan delapan nama di atas. Catatan hasil perlu menyebut backend dan versinya, peran DTLS yang diaktifkan, platform, dukungan IPv6 lokal, serta mode build. Hal ini memudahkan pemisahan kegagalan lingkungan dari perubahan perilaku.

[Angka benchmark upstream](../../tailrtc/README.md#L37) berasal dari percobaan dengan penerima libwebrtc dan perantara jaringan tersendiri. Perangkat percobaan tersebut tidak ada dalam daftar target ini. Hasil tes lokal belum memberi dasar untuk menetapkan angka throughput, latensi, atau kompatibilitas browser bagi streamlyrtc.
