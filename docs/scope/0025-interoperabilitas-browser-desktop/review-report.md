# Review akhir macOS, main, 2026-12-28

**Reviewed by**: Sol (penulis Astra)

**Scope**: 13 berkas, main `f31d6c0` terhadap `65f09ab`

**Verdict**: Approve

## Summary

Saya memeriksa seluruh perubahan 0025 terhadap AC-1 hingga AC-5 untuk M1–M3 di macOS. Ketiga temuan review sudah selesai. Laporan pengembangan mencatat 12 sesi di satu Mac dan membatasi bukti Main10 pada Chrome. Enam sel Linux dan Windows tetap `NotRun`.

## Disposisi temuan

- [BUG-003](bugs/BUG-003.md) selesai. Pemeriksaan mencocokkan PT dan profil HEVC di tiap tahap serta jenis sumber dengan jawaban. Uji regresi menolak profil yang tertukar dan sumber yang keliru.
- [BUG-004](bugs/BUG-004.md) selesai. Pencatat menyediakan ID sebelum tawaran pertama dan mencatat satu kegagalan saat pipa terputus. Uji regresi memeriksa ID baru setelah sesi sukses.
- [BUG-005](bugs/BUG-005.md) selesai. Saya menjalankan halaman uji di memori dengan empat simulasi Web Audio. Penolakan izin saat konstruksi atau saat melanjutkan audio, konteks yang tetap ditangguhkan dan waktu tunggu yang habis masing-masing menghasilkan satu catatan `playback` dengan hasil `Blocked` tanpa pesan galat mentah. Kegagalan dekode tetap menghasilkan `Fail`.

## Strengths

- Nomor gambar baru, kemajuan dekode pada ID dan SSRC yang sama, nada serta balasan per tahap membuktikan kelanjutan sesi saat audio dihentikan dan ditambahkan kembali.
- Probe menunggu pengikatan ulang port sebelum keluar. Pemeriksaan browser mewajibkan status kanal dan koneksi sama-sama `closed`.

## Test coverage

Saya menjalankan `node --test scripts/desktop-evidence.test.mjs` dengan hasil 6/6 dan `git diff --check 65f09ab..f31d6c0` dengan hasil bersih. Saya menelaah [bukti pengembangan](development-report.md) untuk 139 uji Blood dan empat sesi per browser. Pengujian akhir macOS dijalankan terpisah oleh tester.

---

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

# Review ulang, main, 2026-12-28

**Reviewed by**: Sol (penulis Astra)

**Scope**: 12 berkas, main `9a47387` terhadap `65f09ab`

**Verdict**: Approve with nits

## Summary

Saya memeriksa ulang seluruh diff 0025 terhadap spesifikasi dan bukti 12 sesi M1–M3 di macOS. Kedua temuan mayor ditutup. Bukti pengembangan mencakup Chrome, Firefox dan Safari di satu Mac, dengan enam sel Linux dan Windows tetap `NotRun`.

## Disposisi temuan

- [BUG-003](bugs/BUG-003.md) selesai. Validator mencocokkan profil HEVC pada PT terpilih setiap fase serta memeriksa sumber. Saya mengulang kasus PT 35 Main dan PT 51 Main10 dengan jawaban profil 2 pada PT 35. Validator menolak sumber Main dan Main10 pada PT yang keliru serta meluluskan Main10 pada PT 51.
- [BUG-004](bugs/BUG-004.md) selesai. Pengendali membuat ID sebelum percobaan dimulai dan mencatat kegagalan sebelum server berhenti. Saya mengulang akhir pipa sebelum BOUND disusul galat offer. Hanya satu rekaman keluar dengan tahap `awaiting BOUND` dan kejadian terakhir `start`. Uji bawaan memeriksa pergantian ID setelah sesi sukses.

## Minor

### 🟡 Kegagalan izin pemutaran masuk kategori umum, `scripts/desktop-page.mjs:146`

**Problem**: Halaman meneruskan nama galat seperti `NotAllowedError` saat audio ditolak. Pengendali di `scripts/desktop-browser.mjs:119` menerima tahap `playback`, tetapi mengubah nama galat tersebut menjadi `browser`.

**Why it matters**: AC-5 meminta catatan yang cukup untuk mengulangi kasus. Pelaksana perlu membedakan izin pemutaran yang menghalangi pengujian dari galat API browser lainnya.

**Suggested fix**: Tangani penolakan izin saat memulai Web Audio dengan tahap `playback` dan klasifikasi lingkungan `Blocked`. Uji bahwa penolakan izin memiliki hasil terpisah dari kegagalan dekode dan tidak merekam pesan galat mentah.

## Strengths

- Pengukuran gambar, nada dan balasan memakai satu koneksi selama tiga tahap. Pemeriksaan dekode menggunakan ID dan SSRC yang sama di dalam tiap tahap.
- Bind ulang dilakukan sebelum proses pengirim keluar. Validator juga memerlukan bukti penutupan kanal dan koneksi browser.

## Test coverage

Saya menjalankan `node --test scripts/desktop-evidence.test.mjs` dengan hasil 5/5 dan `git diff --check 65f09ab..9a47387` dengan hasil bersih. Laporan pengembangan memuat 139 uji Blood dan empat sesi per browser. Pengujian akhir browser menjadi tugas tester terpisah.
