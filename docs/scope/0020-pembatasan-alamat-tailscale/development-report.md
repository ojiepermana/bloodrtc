# Verifikasi 0020

Tugas filter pada main, dasar dc83623. Developer dev20 (Sol 6.2 medium, dikonfirmasi lewat turn_context Codex) mengerjakan implementasi terkoordinasi. Pemimpin Astra 6.3 medium menulis tes dan menjalankan verifikasi. Tidak ada migrasi data atau dependensi baru.

| Kriteria | Hasil yang diamati |
| --- | --- |
| AC-1 | Kedua batas IPv4 lolos, tetangganya ditolak. Bentuk terpetakan desimal dan heksadesimal dinormalisasi. Batas IPv6 mengikuti enam byte pertama. Dalam mode biasa Chromium mendekode dua gambar dan mengembalikan input pada empat kombinasi LAN dan loopback dengan IPv4 dan IPv6. |
| AC-2 | Delapan belas kandidat terlarang tidak memakai kuota. Dua urutan setter dan jawaban pada pemilik tunggal menghasilkan kebijakan konsisten pada paket pertama. Tawaran tanpa video tetap membolehkan perubahan konfigurasi. |
| AC-3 | Peer terlarang tidak memperoleh balasan saat daftar kosong. Saat A aktif, nominasi sah, respons lama dan SRTCP dari B tidak mengubah persetujuan, laporan atau tujuan. Penghitung sendto mencatat nol upaya terlarang dan soket B kosong. Setelah tenggat dipercepat, satu ConsentExpired diikuti Closed. |
| AC-4 | Alamat lokal pilihan aplikasi tetap muncul dalam SDP. Sesi dengan sertifikat sesuai mengirim video ke A. Sidik salah menghasilkan IdentityMismatch tanpa video. |

Semua perintah akhir keluar 0. `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (130), `sh scripts/session-test.sh` (12), `node scripts/browser-ipv4.mjs --dual --release` (4). Pengujian sesi memakai UDP lokal dan menerjemahkan alamat A hanya di penyedia uji. Tidak ada akun Tailscale yang diuji. Saat menyusun tes, ekspektasi tawaran tanpa video diperbaiki menjadi NoVideo dan kedua sisi DTLS ditunggu hingga siap. Tidak ada perubahan produksi untuk menyesuaikan tes.
