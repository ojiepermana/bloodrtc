# 3. Media, pengiriman ulang, dan estimasi bandwidth

[Indeks plan](README.md) · [Sesi dan transport](02-sesi-dan-transport.md) · [Berikutnya, DataChannel](04-datachannel.md)

## Dari pilihan SDP ke jumlah paket

Dalam [contoh HEVC di `test_sdp`](../../tailrtc/tests/test_sdp.c#L215), peer menawarkan dua codec. Ketika H.265 dipilih, tes memeriksa PT video 108, PT RTX 109, ID TWCC 3, dan ID playout 5. Nilai itu dapat diikuti ke [inisialisasi pengirim](../../tailrtc/src/tailrtc.c#L569). Langkah berikut adalah perhitungan dari kode dengan MTU bawaan, terpisah dari pemeriksaan yang dijalankan oleh tes SDP.

1. [Header dasar RTP](../../tailrtc/src/rtp_rtcp.c#L64) berukuran 12 byte. Playout memakai 4 byte dan TWCC 3 byte. Setelah pembulatan ke kelipatan 4 dan penambahan 4 byte header ekstensi, kedua ekstensi bersama mengambil 12 byte. Total header menjadi **24 byte**.
2. Dari MTU bawaan 1.200, sesi menetapkan anggaran muatan video 1.180 byte. [`tailrtc_rtp_effective_max_payload`](../../tailrtc/src/rtp_rtcp.c#L101) mengurangi ukuran ekstensi sehingga tersisa **1.168 byte** pada contoh ini.
3. Satu unit video terenkode (NAL) H.265 sepanjang 1.170 byte tanpa parameter tambahan akan muat dalam satu paket tanpa kedua ekstensi. Dengan keduanya, [pemecah NAL](../../tailrtc/src/rtp_rtcp.c#L319) melewati 2 byte header NAL dan menyisakan 1.165 byte per fragmen setelah header fragmentasi. Muatan 1.168 byte itu memerlukan **dua slot**.

Contoh ini menunjukkan alasan menelaah negosiasi sebelum kapasitas antrean. Ukuran muatan, ukuran RTP, dan panjang datagram setelah proteksi SRTP merupakan tiga ukuran terpisah.

## Dari frame ke soket

| Titik pengamatan | Perilaku C yang perlu diikuti |
| --- | --- |
| [Masukan video](../../tailrtc/src/tailrtc_send.c#L167) | Pengirim memeriksa koneksi, izin kirim video, dan keberadaan SRTP. `frame->codec` memilih pemaket. PT pada pengirim sudah diambil dari SDP. Kecocokan kedua sumber informasi ini penting ketika menafsirkan kasus gagal. |
| [Menghitung kebutuhan](../../tailrtc/src/tailrtc_send.c#L109) | `tailrtc_video_frame_packet_count` memakai [pembaca NAL](../../tailrtc/src/rtp_rtcp.c#L377) untuk Annex B atau AVCC/HVCC dengan panjang 4 byte berurutan dari byte paling signifikan. Ia menghitung parameter keyframe, NAL utuh, dan fragmen sebelum penggunaan slot. |
| [Mengisi slot](../../tailrtc/src/rtp_rtcp.c#L475) | H.264 dapat menggabungkan SPS dan PPS dalam STAP-A. H.265 dapat menggabungkan VPS, SPS, dan PPS dalam AP. Ketika gabungan tidak muat, parameter dikirim terpisah. NAL besar memakai FU-A atau FU. Penanda akhir frame berada pada paket terakhir dari NAL terakhir. |
| [Menerbitkan paket](../../tailrtc/src/tailrtc_send.c#L74) | Fungsi pengambil slot menyisakan 32 byte untuk pemrosesan selanjutnya. `slab_commit_cb` menyimpan panjang, posisi TWCC, dan waktu antre. [Indeks tulis](../../tailrtc/src/slab.c#L27) maju per paket. Utas I/O dibangunkan saat paket pertama, setiap 32 paket, dan setelah pemaketan menghasilkan paket. |
| [Menyiapkan kiriman](../../tailrtc/src/tailrtc_media.c#L602) | Utas I/O menyalin RTP mentah ke riwayat berdasarkan nomor urut RTP, mengisi nomor TWCC jika ada, lalu melindungi slot dengan SRTP. Identitas slot terlindungi disimpan agar percobaan berikutnya dapat memakai byte yang sama. |
| [Setelah operasi UDP](../../tailrtc/src/tailrtc_media.c#L654) | Jalur sukses mencatat waktu dan ukuran kiriman TWCC ke BWE, memperbarui posisi dalam frame, membebankan byte pada anggaran, lalu melepas slot. Riwayat RTX sudah diisi sebelum operasi UDP. |

Dalam [tes kapasitas](../../tailrtc/tests/test_rtp_packetizer.c#L507), sepuluh NAL H.264 memerlukan 20 paket. Ketika hanya 19 slot tersedia, jumlah slot terpakai dan nomor urut tetap. Setelah satu slot dilepas, semua paket masuk. Kasus ini membuktikan apa yang diperiksa sebelum pemaketan. Penerbitan per paket membatasi kesimpulan tentang pembatalan ketika kegagalan terjadi di tengah pemaketan.

## Kapasitas dan tekanan antrean

| Penyimpanan per sesi | Angka dari sumber | Fungsi |
| --- | --- | --- |
| [Slab video](../../tailrtc/src/tailrtc_internal.h#L40) | 2.048 × 1.500 byte | Menampung paket yang menunggu giliran kirim. |
| [Riwayat video](../../tailrtc/src/tailrtc_internal.h#L470) | 2.048 × 1.500 byte | Menyimpan RTP untuk menyusun RTX ketika diminta penerima. |
| [Antrean audio](../../tailrtc/src/tailrtc_internal.h#L482) | 64 × [1.200 byte](../../tailrtc/include/tailrtc.h#L150) | Menyimpan Opus dan timestamp sampai giliran audio. |

Ketiga area byte itu berjumlah **6.220.800 byte per sesi**. Ini hasil penjumlahan kapasitas struktur, belum mencakup metadata, perataan memori, riwayat BWE, konteks kriptografi, atau SCTP. Ukuran memori proses secara aktual belum diukur.

Empat kondisi bisa terlihat serupa dari aplikasi tetapi memiliki penyebab berbeda.

* **Frame tidak muat.** [Pemeriksaan awal](../../tailrtc/src/tailrtc_send.c#L185) mencatat penolakan dan menandai kebutuhan keyframe. Jika frame bahkan melebihi seluruh slab, [jalur pemulihan](../../tailrtc/src/tailrtc_media.c#L733) dapat menurunkan target bitrate menjadi tiga perempat dengan batas minimum.
* **Pacer menahan video.** [Pengatur laju](../../tailrtc/src/tailrtc_media.c#L144) mengisi anggaran byte berdasarkan waktu, target BWE, dan kondisi jaringan. [Saat anggaran negatif](../../tailrtc/src/tailrtc_media.c#L560), posisi di tengah frame, umur antrean, dan kondisi LAN memengaruhi keputusan untuk menunggu, melanjutkan, atau mengosongkan antrean yang tertinggal.
* **Soket tersendat.** [Jalur kirim](../../tailrtc/src/tailrtc_media.c#L657) langsung mengulangi operasi yang terinterupsi (`EINTR`). Jika soket belum siap tulis (`EAGAIN` atau `EWOULDBLOCK`) atau buffer sistem habis (`ENOBUFS`), [loop I/O](../../tailrtc/src/tailrtc_transport.c#L423) mengatur penantian berikutnya. Gangguan berkepanjangan bisa membuang slot dan meminta keyframe.
* **Audio sedang menunggu.** [Produsen](../../tailrtc/src/tailrtc_send.c#L33) menyalin Opus ke antrean tersendiri. [Konsumen](../../tailrtc/src/tailrtc_media.c#L408) menyusun header RTP audio dan mencoba pengiriman sebelum giliran video, tanpa anggaran pacer video. Setelah percobaan kirim, slot audio dilepas juga ketika UDP gagal. Hasil pemanggilan produsen saja tidak membuktikan audio terkirim.

## Jam media dan jeda pemutaran

[`tailrtc_set_media_clock`](../../tailrtc/src/tailrtc_send.c#L17) memakai satu waktu tangkap dalam nanodetik untuk membentuk acuan video 90 kHz dan audio 48 kHz. [Sender Report](../../tailrtc/src/rtp_rtcp.c#L583) memasangkan waktu Unix yang dikonversi ke NTP dengan timestamp RTP yang diproyeksikan dari waktu monoton. Bila acuan bersama tidak dapat dipakai, fungsi melihat timestamp terakhir pengirim. [Tes jam media](../../tailrtc/tests/media_clock.c#L73) memvariasikan kedua sumber waktu.

[Fungsi RTP dasar](../../tailrtc/src/rtp_rtcp.c#L43) mempertahankan batas sebelumnya ketika RTT berada pada 15 hingga kurang dari 20 ms. [Kebijakan sesi](../../tailrtc/src/tailrtc_media.c#L98) juga melihat audio yang baru dikirim, kehilangan paket, dan penundaan antrean. Misalnya, pada RTT 16 ms, audio aktif yang terkirim dalam dua detik terakhir membuat batas maksimum video menjadi 350 ms. Sesudah audio berhenti, batas itu bisa kembali ke nol. [Tes](../../tailrtc/tests/media_clock.c#L43) membaca nilai tersebut langsung dari header paket.

## Umpan balik dari penerima

[`tailrtc_handle_rtcp_packet`](../../tailrtc/src/tailrtc_media.c#L338) membuka proteksi SRTCP sebelum [parser RTCP gabungan](../../tailrtc/src/rtp_rtcp.c#L625) mengumpulkan peristiwa. Tiap jenis laporan mempunyai pemakai yang berbeda.

| Laporan | Tindak lanjut yang terlihat di kode |
| --- | --- |
| RR, laporan penerima | Blok untuk SSRC video dapat menghasilkan RTT dari laporan pengirim sebelumnya dan waktu tunggu di penerima. RTT memperbarui statistik, BWE, dan keputusan playout. |
| PLI dan FIR, permintaan gambar baru | Parser menyaring pengulangan nomor FIR. [Callback keyframe](../../tailrtc/src/tailrtc_transport.c#L252) juga membatasi frekuensi permintaan dari beberapa sumber dengan jeda 300 ms. |
| NACK, laporan paket hilang | Parser memecah nomor awal dan bitmap kehilangan menjadi hingga [256 nomor](../../tailrtc/src/tailrtc_internal.h#L400). Bila RTX dinegosiasikan, [pemroses NACK](../../tailrtc/src/tailrtc_media.c#L217) memeriksa nomor, usia entri, jeda pengiriman ulang, dan anggaran. [Paket RTX](../../tailrtc/src/rtp_rtcp.c#L553) membawa nomor asli dalam muatan dan memakai SSRC serta nomor urut sendiri. Riwayat yang hilang atau lebih tua dari dua detik dapat memicu permintaan keyframe. |
| TWCC, laporan kedatangan paket | Nomor transport menghubungkan laporan penerima dengan [waktu dan ukuran pengiriman](../../tailrtc/src/bwe.c#L114) video serta RTX. Nomor transport ini berbeda dari nomor RTP yang dipakai NACK. |

### Dari TWCC ke target bitrate

1. [`tailrtc_bwe_on_twcc_feedback`](../../tailrtc/src/bwe.c#L431) mengurai status paket dan memeriksa panjang delta waktu sebelum memperbarui riwayat. [Riwayat 4.096 entri dan jendela laporan 16.384 posisi](../../tailrtc/src/tailrtc_bwe.h#L7) membantu menelusuri nomor yang berputar, laporan terlambat, dan duplikasi.
2. [rate.h](../../tailrtc/src/bwe/rate.h) memperkirakan laju kirim dan laju yang dikonfirmasi. [trend.h](../../tailrtc/src/bwe/trend.h) mengikuti tren per kelompok paket. [owd.h](../../tailrtc/src/bwe/owd.h) menilai perubahan waktu tempuh satu arah. [loss.h](../../tailrtc/src/bwe/loss.h) memperbarui kendali berdasarkan kehilangan paket.
3. [Penggabungan target](../../tailrtc/src/bwe.c#L668) memakai nilai lebih rendah dari target berbasis penundaan dan kehilangan, memperhitungkan kemacetan berkepanjangan, lalu menerapkan batas bitrate. Keputusan memberi tahu aplikasi tersendiri dari perubahan nilai internal.
4. [Target awal](../../tailrtc/src/bwe.c#L14) berasal dari 4 Mbps yang disesuaikan dengan batas. [RTT awal](../../tailrtc/src/bwe.c#L73), [perubahan batas dari aplikasi](../../tailrtc/src/tailrtc_media.c#L510), dan frame yang terlalu besar juga bisa mengubah target. Saat menganalisis laju yang turun, periksa pemicu ini sebelum mengaitkannya dengan laporan jaringan.

### Membaca penghitung

[`frames_sent`](../../tailrtc/src/tailrtc_send.c#L238) bertambah setelah pemaketan dan antre berhasil. [`packets_sent` publik](../../tailrtc/src/tailrtc_media.c#L726) mengikuti kiriman video dan [RTX](../../tailrtc/src/tailrtc_media.c#L325), sedangkan audio mempunyai penghitung sendiri. [`rtcp_sr_sent`](../../tailrtc/src/tailrtc_media.c#L31) bertambah setelah percobaan kirim tanpa memeriksa hasil UDP. `slab_drops` bisa bertambah satu untuk frame yang ditolak atau sejumlah slot yang dibuang. Untuk mengetahui apa yang sampai di peer, bukti yang lebih langsung ada di [pemeriksaan penerima](../../tailrtc/tests/test_session.c#L170).
