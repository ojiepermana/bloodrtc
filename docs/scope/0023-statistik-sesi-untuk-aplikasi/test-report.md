# Hasil pengujian statistik sesi 0023

**AC-1 sampai AC-4 lulus** pada `main` di `667889fd72cb72fa47fd4779286e1fe7320f6d55`. Perbandingan dengan revisi ulasan `fcd97d7` hanya menunjukkan perubahan pada laporan pengembangan dan ulasan. Selisih dari titik cabang `6eed1d0` mencakup 25 berkas. Indeks dan direktori kerja bersih sebelum pengujian.

Lingkungan lokal memakai macOS 27.3.1 arm64, Blood 0.0.23 (`d1b78d0b`), Node.js v26.15.1 dan Chromium 161.0.8219.4.

## Hasil perintah

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `blood check` | 0 | Pemeriksaan paket berhasil. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 139 dari 139 lulus. |
| `sh scripts/session-test.sh` | 0 | 14 dari 14 lulus. |
| `sh scripts/video-test.sh` | 1, 0, 0 | Awalnya 22 dari 23 lulus. Dua pengulangan lengkap masing masing lulus 23 dari 23. |
| `node scripts/browser-ipv4.mjs --dual --release` | 0 | Keempat sesi di loopback dan LAN pada IPv4 dan IPv6 menampilkan piksel AB, mendekode dua frame, menerima satu input dan melepas port. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0023` | 0, 0, 0, 0, 0 | Ketiga tes lulus dalam kelima putaran. |

Pada percobaan pertama, kasus `0013 receiver AC-1 video arrives without audio, with another codec or with no receive permission` mengembalikan `streamlyrtc.DisconnectReason (tag 2)`. Kasus ini mengharapkan video sampai saat audio dinonaktifkan. Saya mengulang seluruh skrip dengan sumber dan perintah yang sama. Galat tersebut tidak muncul lagi dan penyebabnya belum diketahui. Blood melaporkan nol kasus yang dilewati atau ditolak di setiap putaran.

## Bukti penerimaan

| Kriteria | Hasil yang diharapkan | Hasil yang diamati |
| --- | --- | --- |
| AC-1 | Status jalur, proteksi, sesi, asosiasi dan kanal dapat dibedakan. Salinan memuat hasil negosiasi yang berlaku. | Saat `Bound`, hasil negosiasi dan RTT kosong. Setelah bagian data ditutup, sesi dan DTLS tetap aktif sementara SCTP dan kanal mati. Dalam callback putus, hanya ICE masih aktif di antara lima status. Sesudahnya pembacaan menghasilkan `Closed`. Uji Main10 mencocokkan profil 2, PT RTX 111 dan format pilihan. |
| AC-2 | Frame penuh dihitung sekali saat masuk antrean. Total video mencakup RTX sukses. Audio dihitung tersendiri. | Satu keyframe dalam antrean menghasilkan nol kiriman awal. Peer membaca video 800 dan 600 byte, audio 120 byte dan RTX 802 byte. Salinan mencatat 3 paket video dengan 2.202 byte, termasuk 1 RTX dengan 802 byte, serta 1 paket audio dengan 120 byte. Penolakan frame menjaga total lama. Kedua total frame tetap di maksimum `u64` saat jenuh. |
| AC-3 | Laporan, umpan balik dan pembuangan mengikuti kejadian sumber. RTT memakai milidetik dan kedua laju memakai bit per detik. | Satu SR gagal tercatat sebagai satu percobaan. Satu RR tanpa LSR mempertahankan RTT. NACK lima nomor dihitung sekali. Satu penolakan kapasitas dan tiga slot gagal menghasilkan empat pembuangan. Uji RTCP mencatat 4 FIR dan 2 PLI serta memeriksa RTT 62,5 dan 125 ms. Kedua laju berubah dari nol sebelum jawaban menjadi 900.000 bit per detik pada revisi yang diuji. |
| AC-4 | Pembacaan saat pengiriman dan renegosiasi menghasilkan salinan konsisten yang tetap dapat dipakai setelah tutup. Salinan bebas dari rahasia dan isi aplikasi. | Pembaca serentak melihat subtotal RTX paling banyak sebesar total video. Setelah tutup, salinan awal tetap PT 111 stereo, salinan pekerja PT 112 mono dengan kedua laju sama, dan salinan saat audio mati memiliki PT kosong serta stereo salah. Pemeriksaan bidang `SessionStats`, `Negotiated` dan `Video` di `session.blood` menunjukkan hanya status, metadata negosiasi, waktu, laju dan penghitung. |

## Batas bukti

Perbandingan panjang datagram memakai peer lokal di `mixed_tests.blood`. Chromium mengukur hasil dekode secara terpisah. Pemeriksaan atas isi salinan memakai struktur publik dan pemetaan bidang di `stats()`. Dua asersi tambahan dari [ulasan](review-report.md) tentang profil H.264 pada H.265 dan izin ICE terminal hanya tercatat dalam [pengujian terisolasi saat pengembangan](development-report.md).
