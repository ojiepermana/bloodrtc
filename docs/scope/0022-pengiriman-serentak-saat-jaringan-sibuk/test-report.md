# Pengujian 0022 · PASS

Penguji `test22` menjalankan pengujian pada `main` di `e9acdbf3ac617b2400c7e7a0d699793816446f1d` dengan dasar `abf0ae6`. Lingkungan uji memakai macOS 27.3.1 arm64, Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4.

## Eksekusi

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | 0 tiap perintah | Panduan bahasa, pustaka dan topik tersedia |
| `blood check` | 0 | Pemeriksaan lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 136 dari 136 lulus, termasuk tiga pengujian di `mixed_tests.blood` |
| `sh scripts/session-test.sh` | 0 | 14 dari 14 lulus pada revisi yang ditinjau |
| `sh scripts/video-test.sh` | 0 | 23 dari 23 lulus, termasuk tiga pengujian penerima untuk 0022 |
| `node scripts/browser-ipv4.mjs --dual --release` | 0 | Keempat sesi IPv4 dan IPv6 pada loopback dan LAN lulus. Tiap sesi mendekode dua gambar, mengembalikan input dan melepas port |
| `sh scripts/session-test.sh` pada salinan terisolasi | 0 | 14 dari 14 lulus dengan satu pemanggilan tambahan dalam kasus AC-4 |

## Kriteria penerimaan

| Kriteria | Hasil yang diharapkan | Pengamatan |
| --- | --- | --- |
| AC-1 | Kiriman serentak tetap utuh dan batas laju berubah berpasangan | Lima tugas memasok video, audio, pesan, batas laju dan pembacaan statistik. Penerima memeriksa autentikasi dan urutan penanda pada delapan paket per media serta isi 16 pesan teks dan biner berselang-seling. Setiap pembacaan batas menunjukkan pasangan awal atau salah satu dari dua pasangan lengkap. Setelah renegosiasi menonaktifkan audio, kiriman yang menunggu menghasilkan `Disabled` dan antrean audio kosong. |
| AC-2 | Audio dan pesan mendapat giliran saat video menunggu. Kendali SCTP memberi waktu untuk video dan ICE | Dengan saldo video negatif, soket menolak 64 percobaan audio dan menahan datagram DTLS sebelum video dicoba. Penolakan DTLS pada uji terpisah menyisakan 200 kontrol. Dua putaran selanjutnya menyisakan 136 lalu 72 kontrol, memajukan tenggat ICE dan mengirim 64 lalu enam paket video. |
| AC-3 | Media baru dapat dikirim setelah soket pulih dan pesan lama tiba utuh sekali | Setelah waktu uji maju 151 ms, antrean video kosong dan penghitung pembuangan mencapai sedikitnya 2.048 slot. Percobaan ulang memakai datagram DTLS yang sama persis. Penerima memvalidasi audio baru dengan penanda 17. Pengirim mencatat satu paket video baru. Penerima memperoleh 32 pesan biner berurutan lalu teks `last`, tepat 33 pesan. |
| AC-4 | Tutup dan habisnya izin menghentikan sesi saat antrean penuh | Dengan 80 datagram masuk serta antrean video, audio dan pesan penuh, penutupan dari panggilan balik dan kedaluwarsa izin masing-masing menghasilkan satu pemberitahuan putus sesuai alasan, nol paket media terkirim, antrean kosong dan port dapat diikat ulang. Pekerja yang menunggu mendapat `Closed`. Penutupan juga selesai saat masih ada 72 kontrol SCTP. |

## Pemeriksaan tambahan dan batas bukti

Saya membandingkan sumber Blood, berkas native dan skrip sesi pada salinan terisolasi dengan revisi uji. Satu-satunya perbedaan adalah tambahan `stop_busy(false, true)?` sesudah `stop_busy(false)?` di `scripts/session-test.sh`. Kedua pemanggil eksternal selesai, satu pemberitahuan putus muncul, nol paket media terkirim dan port dapat diikat ulang. Kasus ini menjawab [catatan ulasan](review-report.md) dan hanya berjalan pada salinan tersebut.

Uji campuran memakai dua sesi Blood melalui UDP lokal. Pengujian menyimulasikan soket sibuk, waktu pemulihan dan beban kontrol SCTP. Uji penutupan menyiapkan 80 datagram sebelum pemrosesan. Chromium memeriksa regresi video dan input dengan audio nonaktif. Latensi jaringan produksi belum diukur.
