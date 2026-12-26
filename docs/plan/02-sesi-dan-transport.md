# 2. Sesi, negosiasi, dan transport

[Indeks plan](README.md) · [Peta modul](01-peta-modul.md) · [Berikutnya, media](03-media-dan-umpan-balik.md)

## Dari sesi kosong ke jawaban SDP

Contoh yang paling mudah diikuti adalah [`run_session_scenario`](../../tailrtc/tests/test_session.c#L3). Aplikasi menyiapkan satu sesi, memasukkan penawaran SDP dari peer, kemudian menyerahkan pertukaran paket ke utas I/O. Ada tiga titik penting sebelum paket pertama diterima.

1. **Sumber daya lokal sudah ada sebelum penawaran.** [`tailrtc_create`](../../tailrtc/src/tailrtc.c#L193) menyiapkan mutex, antrean, estimasi bandwidth, dan konteks DTLS dengan sertifikat sementara. Sesi mencoba satu soket UDP IPv6 yang juga menerima IPv4, lalu beralih ke IPv4 ketika upaya itu gagal. Sistem memilih port lokal. Sesi juga menyiapkan sarana untuk membangunkan utas, kredensial ICE, dan pengenal sumber (SSRC) video, RTX, serta audio.
2. **Parser memisahkan susunan media dari isi atributnya.** [Lintasan pertama](../../tailrtc/src/sdp.c#L330) mencatat kelompok BUNDLE, identitas bagian media (MID), arah, dan port. [Pemilihan bagian](../../tailrtc/src/sdp.c#L398) mengambil bagian aktif pertama untuk tiap jenis yang dikenali. Port nol masih bisa aktif bila ada `bundle-only` dan MID berada dalam BUNDLE. [Lintasan kedua](../../tailrtc/src/sdp.c#L437) mengaitkan atribut dengan bagian terpilih. Struktur dibatasi [8 bagian media dan 16 kandidat](../../tailrtc/src/tailrtc_internal.h#L79).
3. **Sesi memakai hasil yang sama untuk menjawab dan mengirim.** [`tailrtc_handle_offer`](../../tailrtc/src/tailrtc.c#L505) memilih peran DTLS, menyaring kandidat, menyiapkan dua pengirim RTP, membentuk SCTP bila ditawarkan, dan menerapkan batas bitrate awal. Setelah konfigurasi DTLS dan pembuatan jawaban, fungsi menyimpan statistik negosiasi serta `has_offer`, lalu [memulai utas](../../tailrtc/src/tailrtc.c#L659). Urutan ini penting saat membaca jalur gagal.

| Nilai yang diambil dari SDP | Pemakaian berikutnya |
| --- | --- |
| [Bagian video dan arah](../../tailrtc/src/sdp.c#L607) | Parser memerlukan bagian video yang terpilih, codec yang sesuai, kredensial ICE, dan fingerprint. [Izin kirim video](../../tailrtc/src/tailrtc.c#L142) bergantung lagi pada arah `recvonly` atau `sendrecv` dari sisi peer. Video bisa tetap tercantum tetapi tidak aktif. |
| [Tipe muatan (PT), profil, dan RTX](../../tailrtc/src/sdp.c#L623) | Pemilihan mempertimbangkan H.264 dengan `packetization-mode=1`, H.265, preferensi Main10, dan pilihan cadangan. Hubungan `apt` memasangkan PT RTX dengan PT video terpilih. Sesi meneruskan ID ekstensi playout dan TWCC ke [pengirim RTP](../../tailrtc/src/tailrtc.c#L569). |
| [Opus dan stereo](../../tailrtc/src/sdp.c#L693) | Kecocokan `opus/48000/2`, parameter stereo, dan kemauan peer menerima audio diproses terpisah. [Pembuat jawaban](../../tailrtc/src/sdp_answer.c#L250) membedakan audio nonaktif dan bagian yang ditolak. |
| [Aplikasi SCTP](../../tailrtc/src/sdp.c#L414) | `UDP/DTLS/SCTP` dengan `webrtc-datachannel` menghubungkan port dan batas pesan ke [pengaturan SCTP](../../tailrtc/src/tailrtc.c#L592). |
| [Kredensial, fingerprint, dan setup](../../tailrtc/src/sdp.c#L473) | ICE menggunakan kredensial peer. DTLS membandingkan sertifikat dengan fingerprint SDP. Jika peer memilih `passive`, sesi lokal menjadi klien, kecuali build khusus server yang menolak penawaran ini. Pada pilihan lain sesi lokal menjadi server. |

**Contoh penelusuran.** Pada [`bundle_order_offer`](../../tailrtc/tests/test_sdp.c#L597), audio berada di baris media pertama dengan port nol, sementara urutan grup adalah `v a`. Audio termasuk grup dan memiliki `bundle-only`. [Generator](../../tailrtc/src/sdp_answer.c#L267) mengurutkan MID yang diterima menurut grup, lalu menulis bagian media menurut posisi semula. [Daftar kandidat lokal](../../tailrtc/src/sdp_answer.c#L208) muncul sekali. [Bagian yang ditolak](../../tailrtc/src/sdp_answer.c#L530) tetap menempati posisinya dengan port nol.

## Pemilihan peer

Ada tiga daftar yang sering tertukar. **Kandidat lokal** berasal dari `host_ips` pemanggil dan dipakai untuk jawaban. [Ketika soket hanya IPv4](../../tailrtc/src/tailrtc.c#L470), alamat selain IPv4 disisihkan. **Kandidat remote** dari [parser](../../tailrtc/src/sdp.c#L234) adalah alamat IP numerik UDP komponen pertama, dengan duplikat IP dan port disisihkan. **Peer yang menunggu verifikasi** muncul selama pertukaran STUN dan tersimpan terpisah dari keduanya.

[`tailscale_only`](../../tailrtc/src/tailrtc_transport.c#L14) merupakan pilihan konfigurasi. Pemeriksaan mencakup IPv4 `100.64.0.0/10`, representasi IPv4 dalam IPv6, serta IPv6 `fd7a:115c:a1e0::/48`. Ada pemeriksaan pada [kandidat remote](../../tailrtc/src/tailrtc.c#L537), [tujuan pemeriksaan STUN](../../tailrtc/src/tailrtc_transport.c#L344), pemilihan peer, dan [datagram masuk](../../tailrtc/src/tailrtc_transport.c#L633). Daftar IP lokal untuk jawaban mengikuti jalur tersendiri.

| Peristiwa | Yang terjadi di sumber C | Mengapa perlu dibedakan |
| --- | --- | --- |
| Pemeriksaan keluar | [`send_outbound_stun_checks`](../../tailrtc/src/tailrtc_transport.c#L388) menghubungi kandidat, lalu peer aktif dan calon yang belum terverifikasi. Permintaan memakai [ICE-CONTROLLED](../../tailrtc/src/ice_stun.c#L582). Tujuan, waktu, dan ID transaksi dicatat dalam [128 entri](../../tailrtc/src/tailrtc_internal.h#L468). | Balasan menentukan kecocokan transaksi dan ikut memberi sampel waktu pulang pergi (RTT). |
| Permintaan masuk | [`tailrtc_stun_handle_packet`](../../tailrtc/src/ice_stun.c#L461) memeriksa nama pengguna dan integritas pesan. [`handle_rx_stun`](../../tailrtc/src/tailrtc_transport.c#L500) dapat memilih alamat pertama sebelum ada `USE-CANDIDATE`. | `ice_connected` dan `remote_nominated` menyatakan hal berbeda. |
| Nominasi alamat lain | Pada kondisi awal tertentu alamat bisa langsung berganti. Di luar kondisi itu [daftar tunggu](../../tailrtc/src/tailrtc_transport.c#L138) menampung hingga delapan alamat dan sesi mengirim pemeriksaan balik. [Balasan](../../tailrtc/src/ice_stun.c#L378) dicocokkan dengan transaksi, alamat asal, dan integritas. | Sebelum DTLS selesai, calon yang terverifikasi bisa dipilih saat [paket DTLS pertama](../../tailrtc/src/tailrtc_transport.c#L566) tiba. Setelah sesi terbentuk, [balasan pemeriksaan calon](../../tailrtc/src/tailrtc_transport.c#L532) dapat memindahkan tujuan. |
| Persetujuan peer berakhir | [Balasan 403 terautentikasi](../../tailrtc/src/tailrtc_transport.c#L492) dari peer aktif memicu pemberitahuan putus. Untuk calon yang masih menunggu, entri calon dilepas. [Batas waktu persetujuan](../../tailrtc/src/tailrtc_transport.c#L663) diperiksa sebelum pengosongan antrean berkala. | Penerimaan datagram biasa belum tentu memperbarui waktu persetujuan. Periksa pemanggil `mark_ice_connected` dan nilai `refresh_consent`. |

Contoh pembeda ada pada [migrasi dari A ke B](../../tailrtc/tests/test_session_dualstack.c#L574). B dinominasikan sebelum DTLS selesai pada A. Sesudah DTLS selesai, daftar tunggu dikosongkan. Tes memeriksa bahwa balasan lama dari B tetap mengarahkan video ke A, lalu nominasi dan verifikasi baru mengalihkan video ke B.

## Kapan transport siap

[`tailrtc_demux_packet`](../../tailrtc/src/ice_stun.c#L41) mengenali STUN, DTLS, RTP, dan RTCP. [Loop penerima](../../tailrtc/src/tailrtc_transport.c#L644) meneruskan STUN, DTLS, dan RTCP. Tidak ada cabang pemutaran RTP masuk di sana.

* Setelah ICE mempunyai peer, paket DTLS masuk atau timer dapat memajukan negosiasi. [Mbed TLS](../../tailrtc/src/dtls.c#L488) dan [OpenSSL](../../tailrtc/src/dtls_openssl.c#L412) memeriksa fingerprint SHA-256, profil SRTP, dan pembagian kunci menurut peran. Cabang Mbed TLS memiliki [perakitan ClientHello](../../tailrtc/src/dtls.c#L581) tersendiri.
* [`on_dtls_completed`](../../tailrtc/src/tailrtc_transport.c#L315) membuat konteks SRTP dan membersihkan bahan kunci sementara. Setelah berhasil, ia mengosongkan daftar tunggu, menerbitkan konteks, menandai DTLS dan sesi terhubung, memulai SCTP bila ada, lalu menerapkan RTT awal sebelum `on_connected`. Karena itu callback target bitrate bisa mendahului callback koneksi.
* [SRTP dan SRTCP](../../tailrtc/src/srtp_wrap.c#L34) mengelola arah kirim dan terima secara terpisah, dengan tabel per SSRC dan jendela deteksi pengulangan paket. [Data aplikasi DTLS](../../tailrtc/src/tailrtc_transport.c#L285) masuk ke SCTP. [Statistik](../../tailrtc/src/tailrtc.c#L753) membedakan ICE, DTLS, sesi, asosiasi SCTP, serta kanal data.

## Satu putaran utas I/O

Urutan di [`io_thread_main`](../../tailrtc/src/tailrtc_transport.c#L595) menjelaskan bagaimana aktivitas pada satu jalur memengaruhi jalur lain.

1. [Tunggu aktivitas](../../tailrtc/src/tailrtc_transport.c#L423) pada soket jaringan atau sinyal dari aplikasi melalui pipa atau soket lokal. Hasil pengiriman video sebelumnya ikut menentukan jenis tunggu dan durasi.
2. Baca datagram sampai tidak ada lagi yang siap. Terapkan filter alamat dan normalisasi, lalu teruskan ke pemrosesnya. Umpan balik RTCP dapat memicu RTX langsung pada langkah ini.
3. Periksa permintaan berhenti dan umur persetujuan STUN saat terhubung. Ambang di kode adalah lebih dari 30 detik.
4. [Layani audio](../../tailrtc/src/tailrtc_transport.c#L674), coba keluarkan data DTLS yang tertahan, proses SCTP bila aktif, lalu layani slab video. Simpan hasilnya untuk penantian berikutnya.
5. [Periksa timer](../../tailrtc/src/tailrtc_transport.c#L692). Ambang pemeriksaan STUN ialah 50 ms sebelum ICE, 250 ms bila ada calon belum terverifikasi setelah ICE, atau 5 detik pada kondisi stabil. DTLS yang masih bernegosiasi diperiksa setiap 25 ms ketika syaratnya terpenuhi. Sesudah Sender Report pertama, pemeriksaan laporan berikutnya berjarak sekitar 500 ms.

Angka di atas adalah ambang yang dibaca loop. Waktu aktual turut dipengaruhi penantian soket, jumlah paket masuk, dan lamanya callback aplikasi.

## Perubahan pada sesi berjalan

**Renegosiasi.** [`tailrtc_renegotiate_offer`](../../tailrtc/src/tailrtc.c#L664) mengurai penawaran baru secara terpisah. Fungsi membandingkan MID, codec, PT video, dan PT RTX bila sebelumnya ada. Profil, ekstensi, dan umpan balik video disalin dari penawaran awal. Versi SDP naik sebelum jawaban dibentuk. Setelah berhasil, fungsi dapat mengubah izin kirim, PT audio, stereo, dan batas pesan peer. Ia tidak mengganti keseluruhan `rtc->offer`, membuka ulang ICE atau DTLS, maupun membentuk SCTP baru. [Tes audio](../../tailrtc/tests/session/audio.c#L219) memperlihatkan perubahan yang benar-benar dicoba.

**Putus koneksi.** [`notify_disconnected_once`](../../tailrtc/src/tailrtc_transport.c#L272) menurunkan `connected` dan `dtls_connected`, menandai kegagalan DTLS, serta membatasi pemberitahuan putus. Fungsi ini tidak menghapus `ice_connected`. Membaca satu flag saja dapat memberi gambaran keliru.

**Pelepasan sumber daya.** [`tailrtc_destroy`](../../tailrtc/src/tailrtc.c#L374) meminta berhenti dan membangunkan utas. Pemanggil dari luar menunggu utas selesai. Jika dipanggil dari utas I/O sendiri, jalur itu menandai `destroy_deferred` sehingga [akhir loop](../../tailrtc/src/tailrtc_transport.c#L727) memanggil [`tailrtc_free_resources`](../../tailrtc/src/tailrtc.c#L153). [Tes penutupan](../../tailrtc/tests/test_session.c#L249) memeriksa jumlah callback dan mencoba mengikat kembali port yang dilepas.
