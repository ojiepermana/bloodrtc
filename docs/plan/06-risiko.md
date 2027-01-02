# 6. Risiko dan urutan pendalaman

[Indeks plan](README.md) · [Peta pengujian](05-pengujian.md)

Risiko di sini adalah risiko salah memahami atau menilai acuan C. Prioritas mengikuti dampak kesalahan pada pembacaan modul lain dan seberapa kuat bukti yang tersedia. Pertanyaan terbuka tidak menyatakan adanya cacat pada TailRTC.

## Koreksi terhadap pembacaan README asal

| Keterangan asal | Bukti yang lebih spesifik dalam salinan lokal | Dampak pada rencana |
| --- | --- | --- |
| [Slab 1.024 slot](../../tailrtc/README.md#L10) | [Konstanta](../../tailrtc/src/tailrtc_internal.h#L41) dan [pemeriksaan eksplisit](../../tailrtc/tests/test_rtp_packetizer.c#L43) memakai 2.048 slot. | Gunakan angka dari sumber aktif saat memperkirakan kapasitas dan membaca skenario antrean penuh. |
| [Pengiriman video disebut zero-copy](../../tailrtc/README.md#L10) | Pemaket memang menulis langsung ke slot, tetapi [isi NAL](../../tailrtc/src/rtp_rtcp.c#L175) dan [riwayat untuk RTX](../../tailrtc/src/tailrtc_media.c#L623) masih disalin. | Pisahkan jumlah alokasi, penyalinan byte, dan waktu tunggu ketika menilai biaya pengiriman. |
| [Pesan hingga 262 KiB](../../tailrtc/README.md#L13) | [Batas internal](../../tailrtc/src/tailrtc_internal.h#L425) sebesar 262.144 byte setara 256 KiB. [Batas dari peer](../../tailrtc/tests/test_sctp.c#L437) dapat lebih rendah. | Bedakan satuan byte, kapasitas antrean, dan ukuran maksimum satu pesan. |
| [Peta berkas ringkas](../../tailrtc/README.md#L19) dan [contoh menjalankan tes](../../tailrtc/README.md#L55) | [Daftar build](../../tailrtc/CMakeLists.txt#L70) memisahkan sesi, I/O, media, dan produsen. [Target kedelapan](../../tailrtc/CMakeLists.txt#L151) mencakup persaingan kandidat lintas keluarga alamat. | Gunakan daftar sumber CMake dan panggilan dari masing-masing `main` sebagai indeks penelusuran. |

## Prioritas pertama, keabsahan acuan dan umur sesi

Masalah pada kelompok ini dapat memengaruhi media dan pesan sekaligus. Bukti yang paling berguna adalah urutan peristiwa yang memperlihatkan kapan sesi, alamat, dan sumber daya berubah.

| Risiko | Alasan dan bukti saat ini | Pendalaman yang paling berguna |
| --- | --- | --- |
| Hasil dua konfigurasi build dianggap setara | [Makro khusus server](../../tailrtc/CMakeLists.txt#L114) bersifat `PRIVATE` pada pustaka. [Tes dual stack](../../tailrtc/tests/test_session_dualstack.c#L776) juga memeriksa makro itu. [Tes DTLS](../../tailrtc/tests/test_dtls_srtp.c#L76) membuat kedua peran. | Cocokkan definisi kompilasi yang diterima pustaka dan program uji, backend, serta kemampuan klien yang tersedia. Tandai konfigurasi yang benar-benar dijalankan. |
| Keberhasilan sebagian dianggap sesi siap | [`has_offer`](../../tailrtc/src/tailrtc.c#L659) dipasang sebelum hasil pembuatan utas diketahui. Pada [renegosiasi](../../tailrtc/src/tailrtc.c#L710), versi SDP bertambah sebelum jawaban selesai. | Susun catatan nilai yang sudah berubah pada setiap jalur keluar. Apa yang tersisa bila utas gagal dimulai atau buffer jawaban tidak cukup? |
| Peer aktif, calon, dan persetujuan tercampur | [Tes migrasi](../../tailrtc/tests/test_session_dualstack.c#L574) memperlihatkan balasan terlambat. [Tes 403](../../tailrtc/tests/test_stun.c#L414) memeriksa isi pesan. Pengaruh [batas 30 detik](../../tailrtc/src/tailrtc_transport.c#L663) terhadap sesi dan antrean belum terlihat dalam tes khusus. | Bandingkan alamat sumber, transaksi, waktu persetujuan terakhir, dan tujuan pengiriman berikutnya pada tiga kasus, yaitu nominasi baru, balasan lama, dan persetujuan yang berakhir. |
| Callback dan pelepasan sesi saling bertumpang tindih | [Penutupan dari callback](../../tailrtc/tests/test_session.c#L249) ditelusuri untuk `on_disconnected`. [Pemberitahuan bitrate awal](../../tailrtc/src/tailrtc_transport.c#L336) juga dapat terjadi sebelum `on_connected`. | Pisahkan pemanggil dari utas I/O dan pemanggil luar. Catat callback terakhir, pemilik `user_data`, kapan permintaan berhenti dibaca, dan kapan sumber daya benar-benar dilepas. |

## Prioritas kedua, antrean dan umpan balik

Sesudah alur sesi jelas, cabang media dan DataChannel bisa ditelaah secara paralel. Pertemukan keduanya kembali pada satu putaran [utas I/O](../../tailrtc/src/tailrtc_transport.c#L674).

| Risiko | Alasan dan bukti saat ini | Pendalaman yang paling berguna |
| --- | --- | --- |
| Angka statistik dianggap mewakili paket yang sampai | [Frame masuk antrean](../../tailrtc/src/tailrtc_send.c#L238), [slot terlindungi](../../tailrtc/src/tailrtc_media.c#L602), dan [kiriman tercatat di BWE](../../tailrtc/src/tailrtc_media.c#L702) terjadi pada saat berbeda. | Ikuti satu nomor RTP dari produsen ke peer, lalu cocokkan dengan nomor TWCC dan RTX. Periksa arti `slab_drops` pada penolakan frame dan pembuangan slot. |
| Waktu tunggu video dianggap berlaku juga untuk audio dan data | [Video](../../tailrtc/src/tailrtc_media.c#L657) dapat menyimpan slot untuk percobaan berikutnya. [Audio](../../tailrtc/src/tailrtc_media.c#L463) melepas slot setelah percobaan. [SCTP](../../tailrtc/tests/test_sctp.c#L241) memiliki simulasi operasi tulis tertahan. | Bedakan peristiwa ketika soket belum siap, buffer sistem penuh, dan pacer menunda video. Belum ditemukan contoh yang menggabungkan hambatan soket video dengan antrean audio penuh dan pesan aktif. |
| Perubahan laju disandarkan ke satu sinyal | [RTT awal](../../tailrtc/src/bwe.c#L73), [TWCC](../../tailrtc/src/bwe.c#L668), perubahan batas aplikasi, serta [frame terlalu besar](../../tailrtc/src/tailrtc_media.c#L733) memengaruhi target. | Urutkan perubahan target, callback aplikasi, laju kirim, dan laporan penerima berdasarkan waktu. Pisahkan waktu monoton dari waktu kalender dan timestamp RTP. |
| Contoh renegosiasi audio digeneralisasi ke seluruh sesi | [Dua pemanggilan dalam tes](../../tailrtc/tests/session/audio.c#L255) mengaktifkan dan menonaktifkan audio. Sesi memakai kembali [pilihan video dan SCTP awal](../../tailrtc/src/tailrtc.c#L688). | Bandingkan penawaran awal, jawaban baru, dan nilai yang benar-benar dibaca pengirim setelahnya. Perubahan identitas video, penambahan kanal belakangan, serta pesan sesudah renegosiasi masih perlu dibedakan. |
| Kemampuan SCTP internal dianggap tersedia lewat API publik | [Tes dua kanal](../../tailrtc/tests/sctp/partial_reliability.c#L74) memakai fungsi internal pemilih aliran. [API publik](../../tailrtc/include/tailrtc.h#L142) memakai kanal terpilih. Tidak ditemukan pemanggilan langsung `tailrtc_send_datachannel_binary` di tes lokal. | Pisahkan bukti untuk pesan masuk, kiriman teks, kiriman biner, pesan kosong, dan fragmen antaraliran. Tentukan apakah bukti berasal dari callback publik atau pemeriksaan internal. |

## Prioritas ketiga, bukti dari luar mesin

Beberapa pertanyaan memerlukan materi yang tidak disertakan dalam salinan ini. Pertanyaan tersebut bisa dicatat tanpa menebak keputusan produk.

* **Signaling.** [Jawaban SDP](../../tailrtc/src/sdp_answer.c#L194) mencantumkan `ice-options:trickle`, tetapi [header publik](../../tailrtc/include/tailrtc.h#L118) tidak memperlihatkan fungsi untuk menambahkan satu kandidat. Bagaimana pemanggil mengumpulkan alamat lokal dan meneruskan kandidat yang datang belakangan?
* **Integrasi desktop.** Aplikasi memasok frame, paket Opus, dan jam tangkap. Dari mana asal jam pada tiap platform, bagaimana encoder menerima perubahan bitrate, dan kapan aplikasi menanggapi permintaan keyframe?
* **Browser dan kinerja.** [Benchmark asal](../../tailrtc/README.md#L37) menggunakan lingkungan pengukuran tersendiri. Versi peer, profil media, kondisi jaringan, titik ukur, dan jumlah sesi diperlukan untuk menilai sejauh mana hasil tersebut bisa dibandingkan dengan pengamatan lokal.

Urutan pendalaman yang paling informatif adalah mengonfirmasi konfigurasi acuan, menelusuri satu sesi sampai port dilepas, lalu membandingkan perilaku ketika alamat atau beban berubah. Sesudah itu, bukti integrasi eksternal dapat dibaca dengan konteks yang tepat. Pilihan untuk streamlyrtc tetap terbuka.
