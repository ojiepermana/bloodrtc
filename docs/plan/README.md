# Rencana kajian TailRTC untuk Streamly RTC

**Rencana lanjutan.** [Plan 07, Streamly Receiver native untuk macOS](07-receiver-native-macos.md) mencakup [scope 0027 sampai 0039](../scope/index.md). Bagian di bawah merangkum kajian awal pengirim pada plan 01 sampai 06.

**Tahap 1, plan.** Tujuannya memahami cara kerja mesin C, menelusuri ketergantungan antarbagian, dan menentukan urutan pendalaman yang paling berguna. Semua perilaku, kapasitas, dan angka waktu di sini merujuk pada TailRTC. Keputusan fitur, platform, API, dan implementasi Blood masih terbuka.

Acuannya adalah [salinan lokal TailRTC](../../tailrtc/) dari [LewisOrton/tailremote pada commit `1ee59df1`](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc), sesuai [README proyek](../../README.md). Tautan baris mengacu pada salinan itu.

## Mengapa mulai dari satu sesi

Satu objek [`tailrtc_s`](../../tailrtc/src/tailrtc_internal.h#L499) menyatukan hasil negosiasi, alamat peer, antrean media, dan penghitung. Satu [utas I/O](../../tailrtc/src/tailrtc_transport.c#L595) melayani audio, DataChannel, dan video. Menelusuri satu sesi memperlihatkan hubungan yang mudah terlewat ketika membaca berkas secara terpisah.

* **Jawaban SDP selesai lebih dulu.** ICE menentukan tujuan UDP. DTLS memeriksa identitas peer dan menyiapkan kunci media. Jika ada DataChannel, pembentukan asosiasi SCTP dan pembukaan kanal melalui DCEP menyusul.
* **Keputusan saat negosiasi memengaruhi tiap paket.** ID ekstensi mengubah panjang header, jumlah fragmen, dan kebutuhan slot. Pilihan RTX menentukan apa yang bisa dilakukan ketika paket hilang.
* **Waktu masuk antrean berbeda dengan waktu kirim.** Penghitung frame bertambah di sisi produsen. Estimasi bandwidth memakai waktu pengiriman paket. Pembedaan ini penting untuk membaca statistik dan hasil pengujian.

## Urutan kerja yang disarankan

Urutan ini mengikuti ketergantungan teknis. Kolom hasil menunjuk catatan yang sudah tersedia untuk setiap langkah. Nomor menunjukkan urutan telaah, tanpa menetapkan prioritas fitur streamlyrtc.

| Langkah | Bertumpu pada | Pekerjaan dan alasan | Hasil yang dapat ditinjau |
| --- | --- | --- | --- |
| 1. Tetapkan acuan | Salinan lokal | Cocokkan header publik, daftar sumber CMake, pilihan backend, dan titik masuk tes. Pisahkan pekerjaan mesin dari pekerjaan aplikasi desktop. | [Peta modul dan dependensi](01-peta-modul.md) |
| 2. Ikuti sesi pertama | 1 | Telusuri pembuatan soket, dua lintasan parser SDP, pembentukan jawaban, dan awal utas I/O. Tandai nilai yang dipakai lintas modul. | [Asal parameter sesi](02-sesi-dan-transport.md#dari-sesi-kosong-ke-jawaban-sdp) |
| 3. Ikuti alamat dan identitas peer | 2 | Bandingkan permintaan STUN, balasan yang cocok, nominasi bersaing, dan penyelesaian DTLS. Cari titik pemisahan media dan data. | [Pemilihan peer dan aktivasi transport](02-sesi-dan-transport.md#pemilihan-peer) |
| 4. Ikuti satu frame dan satu paket audio | 2 dan 3 | Bandingkan perkiraan fragmen dengan pemaketan, urutan pengosongan antrean, penanganan soket sibuk, dan jam pengirim. | [Jalur media](03-media-dan-umpan-balik.md) |
| 5. Ikuti pertukaran pesan | 2 dan 3 | Pisahkan pembukaan asosiasi, pemilihan kanal, antrean pengguna, dan pengiriman ulang. Langkah ini dapat dipelajari paralel dengan langkah 4. | [Jalur DataChannel](04-datachannel.md) |
| 6. Ikuti umpan balik sampai ke pengirim | 4 | Telusuri NACK sampai RTX atau permintaan keyframe, lalu TWCC sampai perubahan laju pengiriman dan pemberitahuan ke aplikasi. | [Siklus umpan balik](03-media-dan-umpan-balik.md#umpan-balik-dari-penerima) |
| 7. Ulangi saat sesi berubah | 3 sampai 6 | Bandingkan aktivasi audio belakangan, perpindahan alamat, putus koneksi, dan penghancuran sesi dari callback. Cari data yang bertahan dan yang dilepas. | [Perubahan sesi](02-sesi-dan-transport.md#perubahan-pada-sesi-berjalan) dan [skenario lintas modul](05-pengujian.md#skenario-lintas-modul) |
| 8. Nilai kekuatan bukti | Semua langkah | Pasangkan temuan dengan pemeriksaan dalam tes. Pisahkan simulasi, lalu lintas lokal, dan klaim tentang browser. Urutkan hal yang masih memerlukan bukti. | [Inventaris pengujian](05-pengujian.md) dan [risiko beserta urutan pendalaman](06-risiko.md) |

## Cara membaca hasil

Untuk mengikuti satu contoh dari awal sampai akhir, mulai dari [skenario sesi H.264](../../tailrtc/tests/test_session.c#L3). Bandingkan [pengiriman frame](../../tailrtc/tests/test_session.c#L138), [permintaan ulang paket](../../tailrtc/tests/test_session.c#L189), dan [penutupan sesi](../../tailrtc/tests/test_session.c#L249). Setelah alur dasar jelas, lihat [sesi dengan DataChannel dan audio yang diaktifkan belakangan](../../tailrtc/tests/session/audio.c#L47).

Pemetaan mencakup seluruh berkas C dalam daftar build dan delapan target uji. **Dua program uji C dijalankan langsung dan lulus**, yaitu `test_sdp` dan `test_bwe`. Enam lainnya ditelaah dari kode. [Catatan pengujian](05-pengujian.md) menjelaskan batas bukti ini.

Tahap ini berakhir pada peta kerja dan pertanyaan yang tersisa. Tidak ada keputusan cakupan, spesifikasi perilaku Blood, atau pekerjaan porting di dalam rencana ini.
