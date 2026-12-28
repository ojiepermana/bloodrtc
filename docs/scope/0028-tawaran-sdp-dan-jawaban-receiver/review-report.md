# Ulasan 0028, main, 2026-12-28

**Reviewed by**: Sol (penulis GPT-6.3-Astra)
**Scope**: 8 berkas, uncommitted, seluruh `git diff HEAD` pada macOS. Basis `816f67d89fbe4178b35078687f19dabd971f3717`, tree `6497f2a6f7a3afc88151c90a6b67586ae7d2bb89`. `git ls-files --others --exclude-standard` kosong sebelum laporan ini dibuat.
**Verdict**: Approve with nits

## Ringkasan

Receiver membuat tawaran IPv4 tetap dan menerapkan jawaban satu kali pada transaksi lokal yang cocok. Saya menelusuri jalur pengirim lama, pencocokan SDP, perubahan keadaan dan pelepasan sesi terhadap Plan 07 dan AC-1 sampai AC-4. Satu hitungan pada indeks perlu diperbarui saat menutup scope.

## Minor

### 🟡 Jumlah spesifikasi tertinggal, `docs/specs/index.md:43`

**Masalah**. Baris 0028 menaikkan jumlah entri menjadi 27. Baris 3 dan 9 masih menyatakan total 26.
**Dampak**. Pembaca memperoleh hitungan berbeda antara ringkasan dan tabel.
**Saran**. Saat menetapkan status akhir 0028, perbarui jumlah per status dan total spesifikasi pada pembuka indeks.

## Kekuatan

* `packages/rtc/receiver.blood:95` memeriksa sesi dan kedua teks sebelum validasi. Semua penulisan hasil terjadi setelah validasi berhasil.
* `packages/rtc/receiver_tests.blood:95` mengikat mutasi ke transaksi uji sehingga tes benar-benar mencapai pemeriksaan SDP. Tes kemudian menerapkan jawaban asli pada sesi yang sama.

## Cakupan uji

Tes pasangan memeriksa kandidat, arah, peran DTLS, H.264 dan SCTP. Dua pasangan serupa membuktikan penolakan transaksi dan isi tertukar, sesi lama dan replay. Klien paket juga menguji penolakan, percobaan ulang dan pelepasan lewat API publik. Bukti eksekusi macOS dan regresi Chromium berasal dari [laporan verifikasi](development-report.md). Ulasan ini memeriksa diff dan bukti tersebut secara statis. Koneksi Receiver menunggu 0029.
