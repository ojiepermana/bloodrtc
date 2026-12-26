# 4. Jalur DataChannel

[Indeks plan](README.md) · [Media](03-media-dan-umpan-balik.md) · [Berikutnya, pengujian](05-pengujian.md)

## Empat peristiwa sebelum bertukar pesan

Contoh utama ada di [`run_m3_audio_renegotiation_and_dc_scenario`](../../tailrtc/tests/session/audio.c#L47). Sesi dimulai dengan video dan aplikasi SCTP. Kedua sisi bertukar pesan sebelum penawaran berikutnya mengaktifkan audio. Peristiwa yang terpisah dalam contoh ini menjelaskan mengapa satu indikator koneksi belum cukup.

| Peristiwa | Jalur dalam mesin C |
| --- | --- |
| Bagian aplikasi diterima | [Offer awal](../../tailrtc/src/tailrtc.c#L592) menyediakan port, peran klien atau server, fungsi pengiriman, serta callback kanal. Sesi membuat objek SCTP. [Renegosiasi](../../tailrtc/src/tailrtc.c#L712) memeriksa keberadaan objek lama sebelum menerima bagian aplikasi. |
| Transport terhubung | [`on_dtls_completed`](../../tailrtc/src/tailrtc_transport.c#L315) memulai SCTP bila objeknya tersedia. [`drain_dtls_rx`](../../tailrtc/src/tailrtc_transport.c#L285) meneruskan data aplikasi ke SCTP, sedangkan [jalur keluar](../../tailrtc/src/tailrtc_transport.c#L201) menulisnya kembali melalui DTLS. |
| Asosiasi SCTP terbentuk | [Klien](../../tailrtc/src/sctp.c#L222) memulai pertukaran INIT, INIT_ACK, COOKIE_ECHO, dan COOKIE_ACK. [Pemroses paket](../../tailrtc/src/sctp.c#L233) memeriksa CRC-32C, panjang bagian paket, tag verifikasi, serta keabsahan dan umur cookie pada jalur terkait. |
| Kanal dipilih | [`sctp_dispatch_message`](../../tailrtc/src/sctp_data.c#L265) memproses OPEN dan ACK dari protokol pembukaan kanal (DCEP). Status asosiasi dan kanal dibaca [secara terpisah](../../tailrtc/src/tailrtc.c#L760). |

## Mengapa label kanal berpengaruh

Ketika menerima OPEN, TailRTC memproses label, mengantrekan ACK, lalu meneruskan label melalui callback. Untuk jalur kirim publik, kanal pertama selain `mouse` dapat menjadi pilihan awal. Kanal `input` mendapat prioritas saat dibuka. Kanal `mouse` sendiri bisa memicu callback pembukaan tanpa mengaktifkan jalur kirim publik. [Tes dua urutan pembukaan](../../tailrtc/tests/sctp/partial_reliability.c#L74) memperlihatkan perbedaannya.

Kedua label tersebut menandai aliran interaktif. [Pemroses DATA](../../tailrtc/src/sctp_data.c#L495) dapat langsung mengirim pengakuan selektif (SACK) untuk aliran ini. Pada jalur berurutan biasa, SACK dapat menunggu paket kedua atau timer 20 ms.

Di dalam SCTP, ID aliran menentukan kanal dan PPID menandai jenis muatan seperti teks, biner, atau DCEP. [Perantara callback](../../tailrtc/src/tailrtc_transport.c#L210) meneruskan label saat pembukaan, lalu hanya byte dan panjang saat pesan tiba. ID aliran dan PPID tidak diteruskan ke callback pesan publik. Cara aplikasi membedakan jenis input perlu ditelusuri di pemakai pustaka.

## Satu pesan keluar

1. [`send_datachannel_impl`](../../tailrtc/src/tailrtc_send.c#L258) memeriksa batas peer dan koneksi sebelum memilih jalur teks atau biner. [SDP](../../tailrtc/src/sdp.c#L419) memakai 65.536 byte bila atribut ukuran pesan hilang. [Nilai nol atau terlalu besar](../../tailrtc/src/sdp.c#L533) dipetakan ke 262.144 byte. [Jawaban lokal](../../tailrtc/src/sdp_answer.c#L514) mengiklankan 262.144 byte. Batas kirim ke peer bisa lebih kecil.
2. [`sctp_enqueue_user`](../../tailrtc/src/sctp.c#L500) membaca kanal terpilih, menyalin isi ke buffer melingkar, dan menyimpan deskripsi pesan di bawah mutex. PPID untuk pesan kosong dibedakan dari pesan berisi data. Setelah berhasil, pemanggil membangunkan utas I/O.
3. [`sctp_drain_user_queue`](../../tailrtc/src/sctp_data.c#L204) menunggu ruang bagi seluruh fragmen pesan. Tiap pesan berurutan memperoleh nomor per aliran (SSN). Tiap fragmen memperoleh nomor transmisi asosiasi (TSN). [Kapasitas di sumber](../../tailrtc/src/sctp_internal.h#L45) adalah 32 deskripsi pesan, 512 KiB ruang isi, dan 512 slot kirim dengan muatan maksimum 1.024 byte per fragmen.
4. [`sctp_flush_tx`](../../tailrtc/src/sctp_data.c#L99) memperhitungkan jendela kemacetan, kapasitas yang diumumkan peer, dan byte yang belum dikonfirmasi. Saat kapasitas peer nol, jalur khusus membolehkan satu paket penjajakan jika tidak ada kiriman yang masih menunggu.

Contoh [pesan 80 KiB diikuti penanda urutan](../../tailrtc/tests/test_sctp.c#L561) memerlukan 80 fragmen untuk pesan pertama. Tes memeriksa isi dan urutan di penerima, lalu mengulang dengan kehilangan paket. Jumlah pesan dalam antrean aplikasi saja belum menggambarkan beban SCTP.

## Saat pengiriman tertahan

Ada tiga titik pengamatan berbeda. Aplikasi selesai menyalin ke antrean, SCTP menyerahkan fragmen ke DTLS, lalu peer mengonfirmasi penerimaan. [Mbed TLS](../../tailrtc/src/dtls.c#L760) dan [OpenSSL](../../tailrtc/src/dtls_openssl.c#L551) dapat menyimpan satu datagram tertunda dan melaporkan panjang yang diterima saat operasi tulis masih menunggu. Bila datagram lama belum bisa dikeluarkan, operasi berikutnya dapat mengembalikan nol sehingga posisi kirim SCTP tidak maju.

[`tailrtc_sctp_tick`](../../tailrtc/src/sctp.c#L441) menangani pengulangan pembentukan asosiasi (T1), SACK tertunda, dan pengiriman ulang data (T3). [`sctp_handle_sack`](../../tailrtc/src/sctp_data.c#L613) memperbarui konfirmasi kumulatif dan bagian yang sudah diterima di atas celah, memulihkan hitungan byte bila konfirmasi ditarik, serta dapat memicu pengiriman ulang lebih awal. Kendali ini memiliki jendela sendiri, terpisah dari [pengatur laju video](03-media-dan-umpan-balik.md#kapasitas-dan-tekanan-antrean).

## Satu pesan masuk ketika urutan berubah

Dalam [contoh dua aliran](../../tailrtc/tests/sctp/partial_reliability.c#L287), pesan mouse dengan TSN 500 pada aliran 2 terlambat. Dua pesan pada aliran 0 dengan TSN 502 dan 501 datang terbalik. Setelah pesan 501 tiba, penerima dapat menyerahkan kedua pesan aliran 0 sesuai SSN tanpa menunggu pesan mouse. Kedatangan 500 kemudian tidak mengulang kedua pesan itu. Contoh ini mengisolasi pengurutan data tanpa pertukaran OPEN.

* [Penerima DATA](../../tailrtc/src/sctp_data.c#L454) memakai 128 slot untuk fragmen yang datang di luar urutan. Pesan utuh tanpa syarat urutan, atau pesan utuh yang tepat urutannya pada aliran lain dalam kondisi tertentu, dapat diteruskan lebih awal. Penanda `delivered` mencegah penyerahan ganda.
* [Perakitan fragmen](../../tailrtc/src/sctp_data.c#L321) memakai [satu buffer per asosiasi](../../tailrtc/src/sctp_internal.h#L153). Kasus pesan utuh di atas belum memperlihatkan apa yang terjadi bila beberapa pesan terfragmentasi berselang-seling.
* [FORWARD-TSN masuk](../../tailrtc/src/sctp_data.c#L554) memungkinkan penerima bergerak melewati data yang ditinggalkan peer, memperbarui SSN terkait, serta memeriksa kembali antrean. API kirim publik tidak menyediakan pilihan batas umur pesan atau jumlah percobaan.
* [SHUTDOWN dan ABORT](../../tailrtc/src/sctp.c#L394) diproses pada tingkat asosiasi. Saat menafsirkan penutupan, bedakan status kanal, asosiasi, DTLS, dan umur objek sesi.
