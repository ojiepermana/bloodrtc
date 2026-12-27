# Verifikasi 0022 · PASS

Developer dev22 memakai Astra 6.3 high sesuai metadata Codex. Implementasi terkoordinasi mengikuti rancangan yang diadopsi. Leader Astra menulis tes dan menjalankan verifikasi dengan peer UDP serta Chromium. Pemilik memeriksa paling banyak satu datagram masuk per putaran, lalu timer, hingga 16 permintaan pekerja dan ketiga jalur kirim.

| Kriteria | Tujuan | Pengamatan |
| --- | --- | --- |
| AC-1 | Publikasi utuh | Lima tugas berbagi Producer. Penerima mengautentikasi delapan paket tiap media sesuai penanda dan menerima 16 pesan teks serta biner berurutan. Hanya pasangan laju utuh terlihat. Opus yang menunggu saat renegosiasi menonaktifkannya menghasilkan Disabled. |
| AC-2 | Giliran terbatas | Saldo negatif menahan video sementara 64 upaya audio dan datagram DTLS mencapai soket. Dengan 200 kontrol sintetis, penolakan DTLS mempertahankan 200, lalu tersisa 136 dan 72. ICE diperbarui dan video mengirim 64 lalu enam paket. |
| AC-3 | Pemulihan tiap jalur | Uji awal menunjukkan datagram berikutnya menggantikan datagram yang ditolak. Setelah perbaikan, ciphertext identik dicoba kembali. Setelah 151 ms, 2.048 slot video lama dilepas, audio baru terautentikasi, video baru terkirim dan peer menerima 32 pesan biner lalu satu teks tepat sekali. |
| AC-4 | Berhenti saat sibuk | Dengan 80 datagram masuk dan tiga antrean penuh, penutupan callback dan izin habis masing-masing menghasilkan satu putus, nol media terkirim dan port dapat diikat ulang. Pekerja yang menunggu mendapat Closed. |

Semua perintah wajib keluar 0. `blood check` lulus, `BLOOD_NO_VERDICT_CACHE=1 blood test` 136/136, `sh scripts/session-test.sh` 14/14, `sh scripts/video-test.sh` 23/23. `node scripts/browser-ipv4.mjs --dual --release` lulus 4/4 pada Chromium 161.0.8219.4. Di loopback dan LAN lokal untuk kedua keluarga alamat, dua gambar terdekode, input kembali dan port bebas. Beban campuran memakai peer Blood dan injeksi kegagalan pada salinan sementara penyedia.

Pemeriksaan tambahan `blood lint` keluar 1. Delapan ekspor Producer diuji tetapi belum dipakai program contoh. Peringatan renegotiate dan set_tailscale_only serta saran ukuran VideoFrame juga ada. Tidak ada aturan lint yang dinonaktifkan.

## Pemeriksaan tambahan setelah ulasan

Laporan pertama menghitung dua penutup eksternal dalam rangkaian standar. Reviewer menemukan pemanggilan itu belum aktif. Pada salinan terisolasi dari 3ac469f, Leader menambahkan `stop_busy(false, true)?` setelah `stop_busy(false)?` di scripts/session-test.sh dan menjalankan `sh scripts/session-test.sh`. Semua 14 tes lulus dengan kode 0, termasuk dua penutup yang menunggu, satu pemberitahuan putus, nol paket media terkirim dan pengikatan ulang port. Kasus tambahan ini belum berjalan dalam rangkaian standar. Dua belas pengulangan `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0022` pada sumber yang diulas juga lulus, tiga tes per pengulangan.
