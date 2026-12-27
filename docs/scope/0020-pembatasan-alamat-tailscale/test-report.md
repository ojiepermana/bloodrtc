# Pengujian 0020

Tester test20, Sol 6.2 medium menurut turn_context Codex, menjalankan pengujian independen pada main 668e100 setelah [ulasan](review-report.md). Darwin arm64, Blood 0.0.23, Node v26.15.1 dan Chromium 161.0.8219.4. Semua perintah keluar 0. Tidak ada kasus gagal atau dilewati dalam kumpulan yang dipilih.

| Perintah | Hasil |
| --- | --- |
| `blood check` | Lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 130/130 termasuk batas prefiks, kuota, alamat lokal dan kedua urutan operasi pemilik |
| `sh scripts/session-test.sh` | 12/12 termasuk sesi terbatas, identitas salah dan masa berlaku persetujuan |
| `sh scripts/video-test.sh` | 19/19 |
| `node scripts/browser-ipv4.mjs --dual --release` | 4/4 pada LAN dan loopback IPv4 dan IPv6 |
| `node scripts/browser-ipv4.mjs --migration --release` | 2/2 pada kedua arah dengan nomor RTP berkelanjutan |

AC-1 sampai AC-4 lulus. Pada uji UDP, alamat loopback A dipetakan ke 100.64.0.1. Tidak ada upaya kirim ke B. Tujuan dan izin A tetap terjaga sampai kedaluwarsa sekali. Sidik yang salah gagal terhubung. Lihat [hasil tiap kriteria](development-report.md). Pemilik tunggal menjalankan perubahan konfigurasi dan jawaban secara berurutan. Chromium menguji mode biasa. Tidak ada pengujian pada jaringan Tailscale langsung.
