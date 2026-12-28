# Review, main, 2026-12-28

**Reviewed by**: gpt-6 (author on gpt-6.3-astra and gpt-6.2-sol)
**Scope**: 28 files, uncommitted against `3474e15193be3c87e89ffaa20e59a513a688221a`
**Verdict**: Changes requested

## Summary
Pemindahan probe mempertahankan isi sumber dan pengujian baru membangun serta menjalankan pasangan pada dua tata letak Git. Satu syarat utama pemisahan belum dibuktikan: pembatasan baca masih membuka direktori induk fixture dan artefak di dalamnya. Hasil uji macOS dan gate akhir mengacu pada laporan pengembangan dan masih harus dijalankan pada diff akhir.

## Major
### 🟠 Isolasi membiarkan pembacaan direktori induk fixture, `tests/e2e/split-macos.sh:48`
**Problem**: Kebijakan `allow default` hanya menolak checkout workspace dan dua direktori aplikasi tertentu. Proses build tetap dapat membaca bagian lain `$build`, direktori induk ketiga repo, termasuk salinan fixture, lock dan artefak yang dibuat oleh skrip. Scope 0039 mensyaratkan pengujian tanpa akses ke folder induk dan artefak lama; karena itu kebijakan ini tidak membuktikan batas tersebut.
**Why it matters**: Build dapat lulus sambil bergantung pada berkas di luar repo aplikasi atau dependensi Git yang semestinya dikunci. Klaim kemandirian paket yang menjadi tujuan utama scope tidak dapat ditarik dari pengujian ini.
**Suggested fix**: Batasi akses baca selama build terhadap direktori induk dan artefak yang tidak diperlukan, dengan pengecualian sempit untuk repo Git RTC, cache dan kebutuhan toolchain. Tambahkan pemeriksaan canary yang membuktikan proses build tidak bisa membaca berkas induk yang dilarang, lalu ulangi kedua tata letak.

## Strengths
- Tiga probe yang dipindahkan identik secara byte dengan versi dasar, dan nama program tetap digunakan oleh konsumen workspace.
- Sesi split memeriksa kedua pilihan, penolakan format dan versi pesan, hasil visual serta penggunaan kembali port.

## Test coverage
Laporan pengembangan mencatat pengujian Blood, regresi pengirim dan dua tata letak pada macOS; pengujian akhir pada diff akhir masih tertunda. Pengujian negatif mencakup tawaran, jawaban dan versi pilihan, tetapi belum membuktikan penolakan akses baca terhadap berkas induk fixture.

---

# Review lanjutan, main, 2026-12-28

**Reviewed by**: gpt-6 (author on gpt-6.3-astra and gpt-6.2-sol)
**Scope**: 30 files, uncommitted against `3474e15193be3c87e89ffaa20e59a513a688221a`
**Verdict**: Approve

## Summary
Ulasan ulang mencakup seluruh diff dan berkas baru scope, termasuk penutupan BUG-001. Kebijakan isolasi yang diperbarui menolak pembacaan induk fixture dan repo tetangga, dengan kontrol positif dan negatif di setiap lingkungan; laporan mencatat pengulangan split bersih pada kedua tata letak. Tidak ditemukan blocker atau major. Tes akhir dan pembaruan graph setelah suntingan terakhir tetap menjadi gate berikutnya.

## Strengths
- Tiga probe yang dipindahkan identik secara byte dengan sumber dasar dan pemanggil workspace mempertahankan nama program.
- Pengujian split memeriksa lock bersama, dua tata letak, pilihan 17 dan 42, penolakan format dan versi, serta penggunaan kembali port.
- BUG-001 ditutup dengan pembatasan pembacaan induk dan canary negatif yang dijalankan di setiap lingkungan paket.

## Test coverage
Laporan pengembangan dan BUG-001 mencatat tes Blood, regresi pengirim dan pengulangan split macOS setelah perbaikan. Cakupan negatif mencakup tawaran, jawaban dan versi pilihan. Ulasan ini memeriksa kode dan bukti yang tercatat; tes akhir pada diff akhir belum dijalankan dalam ulasan ini.
