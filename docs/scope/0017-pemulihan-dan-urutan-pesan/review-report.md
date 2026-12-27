# Review, main, 2026-12-27

**Reviewed by**: Terra 6.1 high (`review17b`); implementasi oleh Sol 6.2 high, tes oleh Astra 6.3 medium.
**Scope**: 11 berkas, diff `6d681c6..383e35a` pada `main`.
**Verdict**: Approve

## Ringkasan

Review independen memeriksa perubahan pemulihan DATA terhadap AC-1 sampai AC-5 dan perbaikan BUG-001. Tidak ditemukan blocker atau masalah major dalam pemeriksaan kebenaran fungsional dan interoperabilitas lokal. Pemeriksaan browser dijalankan terpisah oleh pemimpin dan tidak diklaim sebagai hasil review ini.

## Disposisi BUG-001

Perbaikan memajukan SSN yang dilewati sebelum memproses slot dalam batas FORWARD-TSN. Regresi `abandon` mencakup pesan berikut pada aliran yang sama dalam satu dan dua fragmen, pengulangan kontrol, serta pesan sesudahnya; semuanya lulus pada pemeriksaan ulang. BUG-001 dapat ditutup untuk kasus yang dilaporkan.

## Kekuatan

- Pengujian pasangan asosiasi menggunakan tag dan TSN hasil handshake, serta memeriksa isi pesan dan penyerahan sekali pada kehilangan, pengurutan ulang dan pembukaan kembali jendela.
- Pemisahan penyiapan DATA dari penerimaan DTLS mempertahankan paket yang sama sampai transport menerimanya; regresi memeriksa perilaku tersebut.

## Cakupan tes dan bukti

Pada HEAD `383e35ac0fc066fd3618a88fcf8e4ccc5d0b6e84`, `/tmp/17native` mengompilasi `scripts/sctp_test.c` dengan `-Wall -Wextra -Werror` dan menjalankan 11 skenario dengan kode keluar 0. Skenario mencakup pemulihan 80 KiB, pertukaran urutan 256 KiB, satu probe saat jendela nol, penarikan SACK, batas pengiriman ulang, penyerahan lintas aliran, perputaran TSN/SSN dan FORWARD-TSN termasuk BUG-001. Laporan pengembangan mencatat pengujian Blood, dua sesi lokal dan sanitizer terpisah; review ini tidak mengulang atau mengklaim hasil tersebut sebagai pengujian independen.

- [x] Ulasan independen AC-1 hingga AC-5 lulus pada `383e35a`.
