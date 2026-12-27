# Review, main, 2026-12-27

**Reviewed by**: Sol 6.2 high (author on gpt-6.3-astra)
**Scope**: 24 files, main vs origin/main (`6eed1d0..fcd97d7`)
**Verdict**: Approve with nits

## Summary

Statistik membedakan penerimaan frame lengkap, kiriman UDP yang berhasil dan percobaan SR. Pemilik dan pekerja membaca salinan hasil negosiasi dari pemilik I/O yang sama. Implementasi memenuhi AC-1 sampai AC-4. Dua pemeriksaan tambahan bisa menjaga kontrak profil codec dan status ICE terminal.

## Minor

### 🟡 Profil H.264 saat memilih H.265 belum diuji, `video_tests.blood:120`

**Problem**: Tes Main10 memeriksa profil H.265 dan PT RTX. Perubahan `profile_level_id` menjadi `Option<str>` hanya diuji pada hasil H.264 yang berisi nilai.

**Why it matters**: Aplikasi memakai ketiadaan profil H.264 saat menyiapkan encoder H.265. Jika nilai bawaan bidang ini kelak menjadi string kosong dalam `Some`, tes tetap lolos meski kontrak README berubah.

**Suggested fix**: Periksa bahwa `profile_level_id.is_none()` pada jawaban H.265 dan salinan yang dibaca lewat `stats` dalam tes Main10.

### 🟡 Pemeriksaan izin ICE saat putus berkurang, `scripts/session-test.sh:399`

**Problem**: Sebelum perubahan, probe memeriksa bahwa `confirmed` salah dan `consent_until` kosong setelah putus. Kini `probe.blood:126` memeriksa galat `Closed`. Uji callback akhir sudah membaca salinan terakhir, tetapi melewatkan kedua nilai tersebut.

**Why it matters**: Jika snapshot terakhir kelak tetap menampilkan persetujuan aktif, pengujian penutupan bisa tetap lulus. Aplikasi dapat salah menafsirkan jalur ICE yang pernah dipilih sebagai jalur yang masih berizin.

**Suggested fix**: Tambahkan pemeriksaan `!last.confirmed` dan `last.consent_until.is_none()` pada callback `Disconnected` di `stop_busy`, termasuk saat izin kedaluwarsa.

## Strengths

* `video.blood:293` memperbarui kedua total sesudah publikasi satu frame penuh. Penolakan kapasitas dan kegagalan proteksi mengembalikan galat sebelum titik ini.
* `mixed_tests.blood:182` membandingkan ukuran datagram yang diterima peer dengan total video, subtotal RTX dan total audio. Pengujian ini dapat menangkap penghitungan ganda atau hilangnya panjang tag proteksi.

## Test coverage

Saya menelusuri pengujian antrean, kegagalan UDP, kejenuhan total, revisi audio, perubahan laju dan pengiriman ulang peristiwa terminal setelah pelepasan transport. `development-report.md` mencatat 139 tes Blood, 14 tes sesi, 23 tes penerima dan empat skenario Chromium yang lulus. Dua celah cakupan di atas dapat diperiksa dengan asersi pada skenario yang sudah ada.
