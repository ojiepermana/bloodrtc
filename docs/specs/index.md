# Spesifikasi Streamly RTC

**Tahap 3 · 28 Desember 2026 · 36 Accepted, 1 In Progress, 1 Proposed**

[Scope rilis pertama](../scope/index.md) · [Peta kajian](../plan/README.md) · [API TailRTC acuan](../../tailrtc/include/tailrtc.h)

Mulai dari [0002. Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md). Tujuan pertama adalah melihat dua gambar berbeda di browser, menerima input, membalasnya dan melepaskan port. Spesifikasi berikutnya memperluas sesi yang sama. Pemeriksaan alamat dan identitas di 0004 dan 0005 berlaku sejak sesi pertama.

Ada **38 spesifikasi fitur** dengan nomor dan nama berkas yang mengikuti scope. [0001](../scope/0001-demo-header-rtp-dan-jeda-pemutaran.md) tetap demo Blood yang sudah ada. Tidak ada spesifikasi baru untuk demo itu. Status `Proposed` menunjukkan kontrak untuk ditinjau. Spesifikasi 0002 berstatus `Accepted` setelah [pengujian Chromium lokal](../scope/0002-video-dan-input-dalam-satu-sesi-ipv4/test-report.md) pada loopback dan alamat LAN di satu komputer. Spesifikasi 0003 berstatus `Accepted` setelah [pengujian jawaban SDP](../scope/0003-jawaban-sdp-untuk-beberapa-bagian-media/test-report.md) yang mencakup urutan BUNDLE dan header RTP pertama. Spesifikasi 0004 berstatus `Accepted` setelah [uji pemilihan peer dan persetujuan ICE](../scope/0004-pemilihan-peer-dan-persetujuan-ice/test-report.md) melalui soket UDP dan Chromium. Spesifikasi 0005 berstatus `Accepted` setelah [uji identitas peer dan proteksi transport](../scope/0005-identitas-peer-dan-proteksi-transport/test-report.md) pada kedua peran DTLS. Spesifikasi 0006 berstatus `Accepted` setelah [uji penutupan sesi dan pelepasan port](../scope/0006-penutupan-dan-kegagalan-sesi/test-report.md). Spesifikasi 0007 berstatus `Accepted` setelah [uji pengiriman dan pemutaran H.264](../scope/0007-pengiriman-h264/test-report.md). Spesifikasi 0008 berstatus `Accepted` setelah [uji pengiriman H.265 dan dekode Main10](../scope/0008-pengiriman-h265-dan-main10/test-report.md). Spesifikasi 0009 berstatus `Accepted` setelah [uji RTCP dan permintaan keyframe](../scope/0009-laporan-rtcp-dan-permintaan-keyframe/test-report.md). Spesifikasi 0010 berstatus `Accepted` setelah [uji RTX melalui SRTP](../scope/0010-pengiriman-ulang-melalui-rtx/test-report.md). Spesifikasi 0011 berstatus `Accepted` setelah [uji antrean dan pemulihan video](../scope/0011-antrean-dan-pengaturan-laju-video/test-report.md). Spesifikasi 0012 berstatus `Accepted` setelah [uji estimasi bandwidth dan batas bitrate](../scope/0012-estimasi-bandwidth-dan-batas-bitrate/test-report.md). Spesifikasi 0013 berstatus `Accepted` setelah [uji pengiriman Opus](../scope/0013-pengiriman-opus/test-report.md). Spesifikasi 0014 berstatus `Accepted` setelah [uji jam media dan jeda pemutaran](../scope/0014-jam-media-dan-jeda-pemutaran/test-report.md). Spesifikasi 0015 berstatus `Accepted` setelah [uji pembukaan kanal dan pilihan balasan](../scope/0015-pembukaan-dan-pemilihan-kanal/test-report.md). Spesifikasi 0016 berstatus `Accepted` setelah [uji pesan teks dan biner](../scope/0016-pesan-teks-dan-biner/test-report.md). Spesifikasi 0017 berstatus `Accepted` setelah [uji pemulihan dan urutan pesan](../scope/0017-pemulihan-dan-urutan-pesan/test-report.md). Spesifikasi 0018 berstatus `Accepted` setelah [uji IPv4 dan IPv6 pada satu port](../scope/0018-ipv6-dan-operasi-dua-keluarga-alamat/test-report.md). Spesifikasi 0019 berstatus `Accepted` setelah [uji migrasi alamat peer](../scope/0019-migrasi-alamat-peer/test-report.md). Spesifikasi 0020 berstatus `Accepted` setelah [uji pembatasan alamat](../scope/0020-pembatasan-alamat-tailscale/test-report.md). Spesifikasi 0021 berstatus `Accepted` setelah [uji renegosiasi](../scope/0021-renegosiasi-dalam-sesi-aktif/test-report.md). Spesifikasi 0022 berstatus `Accepted` setelah [uji pengiriman serentak](../scope/0022-pengiriman-serentak-saat-jaringan-sibuk/test-report.md). Spesifikasi 0023 berstatus `Accepted` setelah [uji statistik sesi](../scope/0023-statistik-sesi-untuk-aplikasi/test-report.md).

## Peta spesifikasi

Kolom pertama membuka scope asal. Kolom kedua membuka kontrak dan skenario uji. Nomor AC berlaku di dalam satu spesifikasi. Sebagai contoh, `0011/AC-2` merujuk pemeriksaan bahwa 19 slot tidak dapat menerima frame yang memerlukan 20 slot.

| Scope | Spesifikasi | Fase | Ulasan | Bukti utama |
|---|---|---|---|---|
| [0002](../scope/0002-video-dan-input-dalam-satu-sesi-ipv4.md) | [Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) | 1. Sesi pertama | Beta | Gambar berubah, ping dibalas dan port bebas |
| [0003](../scope/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) | [Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md) | 2. Kendali sesi | Beta | Urutan bagian, BUNDLE dan arah pada paket pertama |
| [0004](../scope/0004-pemilihan-peer-dan-persetujuan-ice.md) | [Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) | 2. Kendali sesi | Beta | Pemeriksaan balik, nominasi, 403 dan tenggat izin |
| [0005](../scope/0005-identitas-peer-dan-proteksi-transport.md) | [Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) | 2. Kendali sesi | GA | Sertifikat, peran DTLS dan penolakan kontrol berulang |
| [0006](../scope/0006-penutupan-dan-kegagalan-sesi.md) | [Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) | 2. Kendali sesi | Beta | Kegagalan awal, callback terakhir dan bind ulang |
| [0007](../scope/0007-pengiriman-h264.md) | [Pengiriman H.264](0007-pengiriman-h264.md) | 3. Video | Beta | Profil, pemisah NAL, STAP-A, FU-A dan marker |
| [0008](../scope/0008-pengiriman-h265-dan-main10.md) | [Pengiriman H.265 dan Main10](0008-pengiriman-h265-dan-main10.md) | 3. Video | Beta | Pemilihan Main10, cadangan, AP dan FU |
| [0009](../scope/0009-laporan-rtcp-dan-permintaan-keyframe.md) | [Laporan RTCP dan permintaan keyframe](0009-laporan-rtcp-dan-permintaan-keyframe.md) | 4. Pemulihan video | Beta | SR, RR, RTT dan pembatas PLI serta FIR |
| [0010](../scope/0010-pengiriman-ulang-melalui-rtx.md) | [Pengiriman ulang melalui RTX](0010-pengiriman-ulang-melalui-rtx.md) | 4. Pemulihan video | Beta | OSN, umur riwayat, anggaran dan keyframe |
| [0011](../scope/0011-antrean-dan-pengaturan-laju-video.md) | [Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) | 4. Pemulihan video | Beta | Ukuran paket, reservasi frame dan soket sibuk |
| [0012](../scope/0012-estimasi-bandwidth-dan-batas-bitrate.md) | [Estimasi bandwidth dan batas bitrate](0012-estimasi-bandwidth-dan-batas-bitrate.md) | 4. Pemulihan video | Beta | Laporan TWCC, target encoder dan batas laju |
| [0013](../scope/0013-pengiriman-opus.md) | [Pengiriman Opus](0013-pengiriman-opus.md) | 5. Audio | Beta | Opus, stereo, antrean prioritas dan kiriman gagal |
| [0014](../scope/0014-jam-media-dan-jeda-pemutaran.md) | [Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) | 5. Audio | Beta | Dua jam media, proyeksi waktu dan petunjuk jeda |
| [0015](../scope/0015-pembukaan-dan-pemilihan-kanal.md) | [Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) | 6. Pesan | Beta | Asosiasi SCTP, DCEP dan pilihan kanal balasan |
| [0016](../scope/0016-pesan-teks-dan-biner.md) | [Pesan teks dan biner](0016-pesan-teks-dan-biner.md) | 6. Pesan | Beta | Pesan kosong, ukuran, fragmentasi dan isi |
| [0017](../scope/0017-pemulihan-dan-urutan-pesan.md) | [Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) | 6. Pesan | Beta | SACK, kehilangan, ruang nol dan urutan per aliran |
| [0018](../scope/0018-ipv6-dan-operasi-dua-keluarga-alamat.md) | [IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) | 7. Jaringan | Beta | Alamat kanonik dan pemilihan keluarga soket |
| [0019](../scope/0019-migrasi-alamat-peer.md) | [Migrasi alamat peer](0019-migrasi-alamat-peer.md) | 7. Jaringan | Beta | Calon bersaing, respons lama dan pergantian tujuan |
| [0020](../scope/0020-pembatasan-alamat-tailscale.md) | [Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) | 7. Jaringan | GA | Batas prefiks dan bukti tanpa lalu lintas terlarang |
| [0021](../scope/0021-renegosiasi-dalam-sesi-aktif.md) | [Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) | 8. Sesi terpadu | Beta | Revisi audio, arah video dan kelanjutan pesan |
| [0022](../scope/0022-pengiriman-serentak-saat-jaringan-sibuk.md) | [Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md) | 8. Sesi terpadu | Beta | Giliran tiap jalur, pemulihan dan penutupan |
| [0023](../scope/0023-statistik-sesi-untuk-aplikasi.md) | [Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md) | 8. Sesi terpadu | Beta | Satuan, sumber nilai dan waktu kenaikan penghitung |
| [0024](../scope/0024-pengirim-pada-tiga-sistem-operasi.md) | [Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md) | 9. Kompatibilitas | Beta | Bukti macOS, Linux dan Windows |
| [0025](../scope/0025-interoperabilitas-browser-desktop.md) | [Interoperabilitas browser desktop](0025-interoperabilitas-browser-desktop.md) | 9. Kompatibilitas | Beta | Sembilan pasangan dan hasil per profil |
| [0026](../scope/0026-pengukuran-kinerja-sesi.md) | [Pengukuran kinerja sesi](0026-pengukuran-kinerja-sesi.md) | 9. Kompatibilitas | Beta | Beban berpasangan, titik ukur dan data hilang |
| [0027](../scope/0027-workspace-streamly-rtc-dan-host.md) | [Workspace Streamly RTC dan Host](0027-workspace-streamly-rtc-dan-host.md) | 10. Sesi penerima IPv4 | Beta | Host macOS, paket mandiri dan dua tata letak Git |
| [0028](../scope/0028-tawaran-sdp-dan-jawaban-receiver.md) | [Tawaran SDP dan jawaban Receiver](0028-tawaran-sdp-dan-jawaban-receiver.md) | 10. Sesi penerima IPv4 | Beta | Transaksi lokal, H.264 dan SCTP |
| [0029](../scope/0029-koneksi-ipv4-terlindungi-untuk-receiver.md) | [Koneksi IPv4 terlindungi untuk Receiver](0029-koneksi-ipv4-terlindungi-untuk-receiver.md) | 10. Sesi penerima IPv4 | GA | Nominasi ICE, identitas DTLS, SRTP dan persetujuan |
| [0030](../scope/0030-kanal-input-dibuka-oleh-viewer.md) | [Kanal input dibuka oleh Viewer](0030-kanal-input-dibuka-oleh-viewer.md) | 10. Sesi penerima IPv4 | Beta | Pembukaan DCEP, pilihan dan balasan versi 1 |
| [0031](../scope/0031-frame-h264-dari-paket-srtp.md) | [Frame H.264 dari paket SRTP](0031-frame-h264-dari-paket-srtp.md) | 10. Sesi penerima IPv4 | Beta | Perakitan H.264 dan pembacaan gambar acuan |
| [0032](../scope/0032-viewer-macos-menampilkan-video-dan-input.md) | [Viewer macOS menampilkan video dan input](0032-viewer-macos-menampilkan-video-dan-input.md) | 11. Desktop macOS | Beta | Dekode VideoToolbox dan tampilan Metal pada Blood UI |
| [0033](../scope/0033-sesi-desktop-macos-tanpa-python.md) | [Sesi desktop macOS tanpa Python](0033-sesi-desktop-macos-tanpa-python.md) | 11. Desktop macOS | GA | Penanda bergerak, pilihan pada video dan build native bersih |
| [0034](../scope/0034-antrean-penerima-dengan-batas-waktu.md) | [Antrean penerima dengan batas waktu](0034-antrean-penerima-dengan-batas-waktu.md) | 12. Pemulihan video | Beta | Urutan RTP, batas antrean dan pemulihan Viewer saat decoder tertahan |
| [0035](../scope/0035-laporan-rtcp-dan-pemulihan-gambar.md) | [Laporan RTCP dan pemulihan gambar](0035-laporan-rtcp-dan-pemulihan-gambar.md) | 12. Pemulihan video | Beta | RR terlindungi dan pemulihan gambar melalui PLI |
| [0036](../scope/0036-pemulihan-paket-nack-dan-rtx.md) | [Pemulihan paket NACK dan RTX](0036-pemulihan-paket-nack-dan-rtx.md) | 12. Pemulihan video | Beta | Satu frame setelah perbaikan fragmen H.264 melalui RTX |
| [0037](../scope/0037-statistik-dan-pengukuran-receiver-blood.md) | [Statistik dan pengukuran Receiver Blood](0037-statistik-dan-pengukuran-receiver-blood.md) | 13. Validasi dan pemisahan | Beta | Satu frame dari tangkapan sampai Viewer serta waktu balasan dan perubahan gambar |
| [0038](../scope/0038-validasi-desktop-native-1080p60.md) | [Validasi desktop native 1080p60](0038-validasi-desktop-native-1080p60.md) | 13. Validasi dan pemisahan | Beta | Tiga sesi dan satu kontrol pada macOS |
| [0039](../scope/0039-uji-pemisahan-rtc-host-dan-viewer.md) | [Uji pemisahan RTC, Host dan Viewer](0039-uji-pemisahan-rtc-host-dan-viewer.md) | 13. Validasi dan pemisahan | GA | Dua tata letak Git pada macOS |

## Cara membaca kontrak

* **Requirements** memuat hasil yang dapat diuji. **Feature design** menetapkan masukan, asal nilai, keadaan, kepemilikan, kegagalan dan skenario. **Build plan** mengurutkan pekerjaan mendatang menurut pendekatan Tracer Bullet dari scope. Setiap langkah dan skenario mengacu ke AC yang sama.
* **Decision** dan **Rationale** menjelaskan pilihan. **Consequences** mencatat biaya dan perbedaan yang disengaja dari [TailRTC karya Lewis Orton pada revisi `1ee59df1`](../../README.md). Tautan kode dan tes menunjuk salinan lokal. **References** juga menghubungkan aturan protokol dengan dokumen aslinya. Draf ekstensi TWCC diperlakukan sebagai rujukan format.
* Batas produk seperti pesan 262.144 byte, Opus 1.200 byte, peran DTLS dan profil proteksi berasal dari scope. Kapasitas internal, interval penjadwalan dan ambang estimator C menjadi **nilai awal yang dapat diuji**. Nilai baru yang ditandai sebagai usulan perlu dibandingkan dengan bukti penerima. Parameter pengukuran 0026 tidak menentukan ambang kelulusan kinerja.
* Tingkat Beta mencakup verifikasi dan pengujian fitur. GA pada 0005, 0020, 0029, 0033 dan 0039 juga memerlukan ulasan independen serta dokumentasi integrasi pada tahap implementasi. Tinjauan dokumen tidak menggantikan verifikasi tersebut.

## Kontrak Blood bersama

Nama di bawah adalah usulan operasi dalam namespace `streamlyrtc`. Tabel menyatakan arti nilai dan efek kegagalan yang perlu dipertahankan saat memilih tanda tangan Blood. Tipe `u8`, `u16`, `u32` dan `u64` merupakan bilangan tanpa tanda. `Option<T>` membedakan nilai belum tersedia dari nol. `()` berarti operasi selesai tanpa hasil tambahan. Gunakan kegagalan bertipe melalui `fails` sesuai panduan Blood. Tidak ada persyaratan kesamaan nama, kode galat numerik atau ABI C.

### Operasi publik

| API C | Usulan Blood | Batas pemanggilan dan pemilik hasil |
|---|---|---|
| `tailrtc_create`, `tailrtc_local_port` | `create`, `local_port` | 0002 dan 0006. Satu `Session` memiliki transport. Port `u16` dipilih sistem |
| `tailrtc_set_preferred_codec`, `tailrtc_set_prefer_h265_main10` | `set_preferred_codec`, `set_prefer_h265_main10` | 0007 dan 0008. Hanya sebelum jawaban pertama berhasil |
| `tailrtc_set_tailscale_only` | `set_tailscale_only` | 0020. Konfigurasi dan jawaban diurutkan agar tidak memakai kebijakan campuran |
| `tailrtc_handle_offer`, `tailrtc_renegotiate_offer` | `answer`, `renegotiate` | 0003 dan 0021. Pemanggil memiliki `Answer`, teks SDP utuh dan hasil pilihan |
| `tailrtc_set_bitrate_limits` | `set_bitrate_limits` | 0012. Pasangan batas dalam bit/detik dapat diperbarui saat berjalan |
| `tailrtc_set_media_clock` | `set_media_clock` | 0014. Acuan monoton nanodetik untuk kedua media |
| `tailrtc_send_video_frame_ex` | `send_video` | 0007, 0008 dan 0011. Jumlah paket diterima antrean sebagai `u32` |
| `tailrtc_send_audio_packet` | `send_audio` | 0013. Antrean prioritas menerima hingga 64 paket Opus dengan waktu RTP 48 kHz |
| `tailrtc_send_datachannel`, `tailrtc_send_datachannel_binary` | `send_text`, `send_binary` | 0015 sampai 0017. Satu pesan diterima pada kanal terpilih |
| `tailrtc_get_stats` | `stats` | 0004, 0005 dan 0023. Pemanggil memiliki salinan `SessionStats`. Status ICE, izin dan RTT STUN tersedia sejak 0004. Upaya SR dan penerimaan RR tersedia sejak 0005 |
| `tailrtc_destroy` | `close`, `close_handle`, `CloseHandle.close` | 0006. `Deferred` di callback, `Complete` setelah pelepasan selesai |

### Nilai dan umur data

| Nilai | Isi dan asal |
|---|---|
| `Config` | `preferred_codec: VideoCodec`, `prefer_h265_main10: bool`, `mtu: u16`, `min_bps: u32`, `max_bps: u32`, `tailscale_only: bool`. Nilai bawaan di 0002. Registrasi penerima peristiwa dilakukan saat `create` |
| `Negotiated` | `video` berisi `codec`, `enabled`, `mid`, `pt`, `fmtp`, profil, PT RTX dan ID ekstensi opsional serta izin umpan balik 0003. Tambahkan `audio_enabled`, `audio_pt`, `audio_stereo`, `has_application` dan `peer_max_message_size: Option<u32>` dari 0013 dan 0016. Tanpa SCTP batas pesan bernilai `None` |
| `Session` | Satu peer, satu port UDP, satu identitas sementara, satu pengirim video, paling banyak satu pengirim audio dan satu asosiasi SCTP. Semua keadaan sementara berakhir bersama sesi. Aplikasi memiliki hak atas pegangan yang diterimanya |
| Masukan | `str` dan `[u8]` dipinjam selama operasi. Sesi hanya menyimpan salinan atau hasil pemaketan. Satuan panjang adalah byte. Data di jaringan memakai urutan byte sesuai protokol |
| Pemberitahuan | `Connected`, `Disconnected(reason)`, `RequestKeyframe`, `TargetBitrate(bps)`, `ChannelOpened(label)` dan `Message(bytes)` sesuai enam callback acuan. Penerima opsional dipertahankan hingga callback terakhir. Label serta isi pesan hanya dipinjam selama callback |

### Kesiapan dan kegagalan

`Bound → Checking → Securing → Connected → Closing → Closed` adalah jalur normal. Sebelum `Connected`, izin untuk mengirim dan kesiapan proteksi dapat tiba dalam kedua urutan. Jalur lain, termasuk gagal sebelum terhubung dan penutupan dari callback, ada di 0006. Status SCTP dan kanal berada di luar urutan utama itu.

| Kondisi | Hasil yang dapat ditindaklanjuti |
|---|---|
| `InvalidConfig`, `InvalidOffer`, `NoVideo`, `NoAddress`, `IncompatibleOffer` | Perbaiki konfigurasi atau masukan. Kegagalan validasi tidak menerbitkan revisi |
| `InvalidFrame`, `InvalidAudio`, `CodecMismatch`, `TooLarge`, `FrameTooLarge` | Perbaiki isi, format atau ukuran. Frame melampaui kapasitas total dapat menurunkan target encoder |
| `WrongState`, `NotReady`, `Disabled` | Periksa tahap sesi, hasil negosiasi dan status kanal. Periksa ulang `NotReady` saat kesiapan berubah. Jalur `Disabled` memerlukan perubahan negosiasi |
| `QueueFull`, `Busy` | Data atau revisi belum diterima. Pemanggil boleh mengulang bila sumber daya sudah tersedia |
| `AnswerFailed` | Penyusunan jawaban gagal. Hasil sebelumnya tetap berlaku bila ini renegosiasi |
| `Io`, `Protection` | Gagal memperoleh sumber daya atau menyiapkan transport. Sesudah jawaban sukses, kegagalan terminal dilaporkan melalui `Disconnected` menurut 0006 |
| `Closed` | Tolak kiriman baru. `close` dapat dipanggil ulang. `stats` masih tersedia saat callback putus terakhir |

Pada beberapa kesalahan sekaligus, periksa penutupan lebih dulu, kemudian validitas nilai dan ukuran, kesiapan koneksi, izin jalur dan kapasitas. Pemeriksaan `answer` serta `renegotiate` mendahulukan tahap pemanggilan. Mengulang pengantrean yang sudah berhasil dapat menghasilkan duplikat. Aplikasi bertanggung jawab atas signaling, encoder, dan izin menerapkan input. Tidak ada penyimpanan permanen atau telemetri eksternal.

## Bukti yang masih dibutuhkan

[Plan 05](../plan/05-pengujian.md) mencatat dua program C pernah lulus lokal, `test_sdp` dan `test_bwe`. Enam target lain ditelaah dari kode. Tiga tes demo Blood hanya memeriksa perhitungan. Skenario 0002 sampai 0023 sudah dijalankan. Bukti untuk spesifikasi 0024 dan 0025 masih belum lengkap. [Pengukuran 0026](../scope/0026-pengukuran-kinerja-sesi/final-report.md) diterima untuk satu sesi macOS. [Pengujian browser 0025](../scope/0025-interoperabilitas-browser-desktop/final-report.md) mencakup tiga pasangan pada macOS.

Untuk hasil mendatang, pisahkan uji nilai dan waktu buatan, pengamatan soket dengan peer terkendali, sesi browser nyata dan pengukuran kinerja. Gunakan `run_id` lokal untuk memasangkan bukti tanpa mencatat kunci atau isi pengguna. Pekerjaan yang ditunda dan batas di luar produk tetap mengikuti [indeks scope](../scope/index.md).
