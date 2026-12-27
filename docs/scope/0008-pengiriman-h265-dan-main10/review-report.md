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

## Review tindak lanjut revisi terintegrasi

**Reviewed by**: GPT-6 (implementasi oleh Sol 6.2 dan tes oleh Astra 6.3)
**Scope**: 5 file, `b659fa3..defe441`; tindak lanjut BUG-001 dan BUG-002 pada cakupan `bb51345..defe441`.
**Verdict**: Approve

Kedua temuan awal telah ditangani melalui tes yang memeriksa perilaku yang diminta tanpa mengubah kode produksi. Tidak ada temuan baru dalam diff tindak lanjut yang diperiksa.

- **BUG-001 — selesai**: `video_tests.blood` menguji DON tanpa `=`, pemisah tambahan, DON duplikat, profil duplikat, dan fallback ke PT 108; masukan dengan spasi sah memilih PT 110 dan memeriksa fmtp jawaban yang dinormalisasi. Ini mencakup cabang yang disebut dalam temuan awal.
- **BUG-002 — selesai**: `scripts/video-test.sh` memberikan minimum LayerId pada SPS dan minimum TID pada PPS, lalu membandingkan payload AP lengkap, termasuk header `96, 18` dan ketiga unit, untuk HVCC dan Annex B. Fixture membedakan pemilihan kedua minimum secara independen.

**Bukti pengujian**: `development-report.md` melaporkan `blood test -k 0008` dan `./scripts/video-test.sh --main10` lulus, serta pemeriksaan lanjutan lengkap. Perintah tidak dijalankan ulang dalam review tindak lanjut ini; kesimpulan tentang eksekusi berasal dari laporan tersebut.
