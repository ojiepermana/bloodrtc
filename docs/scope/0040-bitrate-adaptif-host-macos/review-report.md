# Review, f5da48e, 2027-01-02

**Reviewed by**: GPT-6 (author: Astra 6.3, Sol 6.2)
**Scope**: 15 berkas, f5da48e vs f5ad609
**Verdict**: Changes requested

## Summary
Perubahan menghubungkan umpan balik TWCC dan receiver report ke target encoder Host serta menampilkan target dan laju kirim. Unit test menguji perhitungan dan parser secara terpisah, tetapi jalur sesi native yang menghubungkan keduanya belum diuji sampai penerapan ke encoder. Pengujian fisik dua Mac memang masih ditunda sesuai keputusan pengguna.

## Major
### 🟠 Jalur RR sampai penerapan encoder belum diuji, `apps/desktop/host/remote.blood:259`
**Problem**: Tes RTCP hanya memeriksa daftar loss, sedangkan tes Host memanggil `receiver_loss` dan `encoder_rate` secara langsung. Skenario Viewer native yang ada tidak menyuntikkan loss atau memeriksa target encoder; E2E yang memeriksa penerapan target hanya memakai Chromium dan TWCC. Tidak ada tes yang membuktikan laporan RR melewati `poll`, dikonsumsi dalam loop sesi, lalu mengubah encoder, termasuk ketika beberapa laporan tiba sebelum waktu sampling dan ketika encoder menolak perubahan.
**Why it matters**: Integrasi dan urutan state pada jalur utama Viewer macOS dapat gagal meskipun kedua kelompok unit test tetap lulus; target mungkin tidak berubah atau angka panel berbeda dari nilai yang benar-benar diterapkan.
**Suggested fix**: Tambahkan tes integrasi deterministik yang menjalankan loop Host dengan laporan RR terautentikasi atau transport uji dan encoder yang dapat menerima maupun menolak perubahan. Verifikasi penurunan, pemulihan, urutan beberapa laporan, serta nilai yang tetap setelah penolakan.

## Strengths
- Tes parser RR memeriksa SSRC audio, laporan duplikat atau lama, dan wrap nomor urut.
- Kebijakan feedback diuji untuk loss beruntun, pemulihan, prioritas TWCC, dan batas profil; E2E Chromium memeriksa target yang benar-benar diterima VideoToolbox.

## Test coverage
Perhitungan RR, batas TWCC, parsing RR, dan satu penerapan target melalui Chromium tercakup. Integrasi RR native ke encoder, termasuk cabang penolakan, belum tercakup. Review ini tidak menjalankan ulang suite; pemeriksaan akhir dikoordinasikan oleh pemimpin review.

# Review ulang, 3ee4a6b, 2027-01-02

**Reviewed by**: GPT-6 (author: GPT-6.3 Astra, GPT-6.2 Sol)
**Scope**: 18 berkas, 3ee4a6b vs f5ad609
**Verdict**: Approve

## Summary
Perubahan menghubungkan umpan balik TWCC dan RR ke target encoder Host serta menampilkan target dan laju video terkirim. Commit 3ee4a6b menambahkan pengujian integrasi untuk temuan sebelumnya: laporan RR melewati transport SRTCP dan loop Host hingga encoder menerima atau menolak target. Tidak ditemukan masalah baru yang perlu ditindaklanjuti dalam scope review ini.

## Strengths
- Fixture native menguji beberapa RR dalam satu compound, pemulihan, penolakan encoder, dan nilai yang dipertahankan panel.
- Tes parser memeriksa SSRC audio, laporan duplikat dan lama, serta wrap nomor urut; tes kebijakan mencakup prioritas TWCC dan batas profil.

## Test coverage
Tes unit mencakup parsing dan kebijakan feedback, sedangkan skenario Chromium dan Viewer native mencakup penerapan target ke encoder. Review ini tidak menjalankan ulang suite; pemeriksaan akhir dikoordinasikan pemimpin review. Pengukuran fisik dua Mac tetap ditunda sesuai keputusan pengguna dan scope masih berstatus in-progress.
