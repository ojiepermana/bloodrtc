# Review, main, 2026-12-27

**Reviewed by**: GPT-6 (author pada Sol 6.2 dan Astra 6.3, sesuai laporan pengembangan)
**Scope**: 12 file, `bb51345..14dfab9`
**Verdict**: Changes requested

## Summary
Perubahan menghubungkan preferensi Main10 dan statistik negosiasi dengan pemaketan HEVC Annex B dan HVCC. Jalur utama, pilihan cadangan, batas antrean, serta penerimaan dan dekode Main10 memiliki bukti uji. Cabang validasi fmtp yang berubah belum mempunyai pengujian pada implementasi Blood.

- [x] Review independen terhadap diff lengkap dan AC-1 sampai AC-4 telah dilakukan.

## Major
### 🟠 Validasi fmtp baru belum diuji, `sdp_media.blood:75`
**Problem**: Penolakan parameter yang dikenal tetapi tidak memiliki tepat satu `=`, penolakan duplikat, serta normalisasi spasi di sekitar kunci dan nilai tidak diperiksa oleh tes Blood. Tes 0008 memeriksa DON yang bernilai nonnol, tetapi tidak memeriksa bentuk cacat atau duplikat pada cabang ini.
**Why it matters**: Cabang ini menentukan apakah tawaran yang memerlukan DON diterima atau diabaikan. Regresi dapat memilih PT yang tidak cocok dan menghasilkan paket yang tidak bisa diuraikan penerima, atau menolak tawaran yang sah.
**Suggested fix**: Tambahkan tes negosiasi untuk parameter DON yang cacat dan duplikat, termasuk fallback atau `NoVideo`, serta fmtp sah dengan spasi dan hasil jawaban yang dinormalisasi.

## Minor
### 🟡 Header AP dengan LayerId dan TID berbeda belum diuji, `video.blood:177`
**Problem**: Tes penerima menggunakan VPS, SPS, dan PPS dengan LayerId dan TID yang sama, sehingga tidak membuktikan pengambilan nilai minimum masing-masing secara independen.
**Why it matters**: Kesalahan pada dua komponen header AP tidak terlihat pada fixture saat ini dan dapat menyebabkan penerima salah menginterpretasikan parameter untuk lapisan atau temporal yang berbeda.
**Suggested fix**: Tambahkan fixture dengan minimum LayerId dan TID pada NAL yang berbeda, lalu periksa header AP dan isi setiap unit setelah penerimaan.

## Strengths
- Tes penerima memeriksa AP, FU, marker, timestamp, PT, urutan dan isi fragmen untuk kedua format, termasuk parameter besar.
- Reservasi antrean diuji pada batas tepat 2048 dan terhadap kegagalan tanpa perubahan antrean; uji terpisah mendekode gambar Main10 yang diterima.

## Test coverage
AC-1 dan AC-2 mencakup pemilihan Main10, Main, profil absen, H.264, `NoVideo`, RTX, statistik dan batas perubahan preferensi. AC-3 dan AC-4 mencakup format, AP, FU, masukan terpotong, ukuran antrean dan dekode Main10. Celah terarah pada parser fmtp dan header AP dijelaskan di atas. Perintah uji tidak dijalankan ulang dalam review ini; hasil eksekusi yang dirujuk berasal dari development-report.
