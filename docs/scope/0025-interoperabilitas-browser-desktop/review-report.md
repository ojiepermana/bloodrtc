# Review, main, 2026-12-28

**Reviewed by**: Sol (penulis Astra)

**Scope**: 9 berkas, main `29e504a` terhadap `65f09ab`

**Verdict**: Changes requested

## Summary

Saya membaca seluruh diff probe Blood, pengendali dan halaman browser, klasifikasi, pengujian serta laporan 0025. Cakupan penerimaan terbatas pada M1, M2 dan M3 di macOS. Bukti mencakup dua gambar baru dan empat balasan per tahap, tetapi klasifikasi Main10 dapat lulus dengan profil yang tidak sesuai dan beberapa kegagalan kehilangan catatan percobaan.

## Major

### 🟠 Main10 dapat lulus dengan PT milik Main, `scripts/desktop-evidence.mjs:31`

**Problem**: Pemeriksaan mencari profil yang diminta di seluruh tawaran kemudian mencocokkan hanya nama codec dan PT jawaban dengan tawaran. Saya menjalankan `classify` pada salinan fixture Node dengan tawaran H265 PT 35 profil 1 dan PT 51 profil 2, jawaban PT 35 profil 2 serta sumber HEVC Main. Ketiga tahap menghasilkan `requested: Pass` dan `playback: Pass` untuk Main10. Pengujian bawaan juga meluluskan rekaman tanpa sumber.

**Why it matters**: AC-3 memerlukan dekode profil yang diminta. Regresi pemilihan PT atau pembuatan pola 8 bit dapat diberi status lulus pada pengujian Main10. Bukti gambar dan kenaikan penghitung dekode cukup untuk menunjukkan pemutaran tetapi tidak menentukan kedalaman bit.

**Suggested fix**: Cocokkan profil HEVC pada PT tawaran dengan jawaban tiap tahap dan periksa sumber yang direkam terhadap profil terpilih. Pertahankan jalur H.264 Baseline dan kasus M3 dengan profil absen dan sumber Main. Tambahkan uji negatif untuk PT yang tertukar dan sumber salah atau hilang, serta uji positif untuk Main10 dan cadangan.

### 🟠 Kegagalan pengirim kehilangan catatan sesi, `scripts/desktop-browser.mjs:145`

**Problem**: Ketika probe berhenti sebelum mengeluarkan BOUND, SDP atau CLOSED, pembacaan melempar galat. Penangan HTTP langsung memanggil `finish(1)` yang menutup server sebelum halaman dapat mengirim `failure`. Jika percobaan baru gagal sebelum POST offer pertama, pencatat di baris 120 masih memegang ID dan fase sesi sebelumnya.

**Why it matters**: AC-5 memerlukan identitas percobaan, tahap gagal dan kejadian terakhir. Penolakan offer atau kegagalan tutup dapat menghasilkan hanya pesan stderr umum. Kesalahan API browser saat memulai kasus berikutnya dapat dikaitkan dengan sesi yang sudah lulus.

**Suggested fix**: Catat hasil gagal tepat sekali saat penangan server gagal dengan identitas percobaan aktif, fase dan penanda terakhir yang aman. Sertakan identitas dan fase dari halaman untuk kegagalan sebelum offer. Bersihkan rekaman lama setelah hasil dicatat. Uji pengirim yang berhenti saat offer atau close serta kegagalan awal sesudah percobaan sukses. Pertahankan penyaringan SDP dan pesan galat mentah.

## Strengths

- Penanda nomor pada piksel dan dua sampel dekode dengan ID serta SSRC yang sama memberikan bukti video baru setelah renegosiasi meski penghitung Firefox kembali ke nilai kecil.
- Probe menunggu konfirmasi sebelum keluar sehingga pemeriksaan bind ulang berlangsung selama proses masih hidup. Hasil juga memerlukan dua status tertutup pada browser.
- Laporan membatasi klaim Safari ke sumber 8 bit dan mencatat enam sel Linux serta Windows sebagai `NotRun`.

## Test coverage

Saya menjalankan `node --test scripts/desktop-evidence.test.mjs` dengan hasil 2/2 dan `git diff --check 65f09ab..29e504a` dengan hasil bersih. Saya memeriksa laporan pengembangan yang memuat 139 uji Blood dan 12 sesi nyata M1–M3. Pengujian browser akhir dijalankan terpisah oleh tester. Uji negatif sudah mencakup versi, media, input dan penutupan. Dua jalur galat di atas masih memerlukan pengujian regresi.
