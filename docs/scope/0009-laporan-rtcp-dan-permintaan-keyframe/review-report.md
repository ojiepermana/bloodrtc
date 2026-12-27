# Review, main, 2026-12-27

**Reviewed by**: GPT-6 Codex (produksi oleh Sol 6.2; tes dan dokumentasi oleh Astra 6.3)
**Scope**: 9 file, `a53944f..9e02ccf`
**Verdict**: Changes requested

## Summary

Perubahan ini menambahkan SR berkala, RTT dari RR yang cocok, serta pembatas bersama untuk PLI dan FIR. Validasi gabungan dan uji loopback memberikan cakupan yang baik untuk kasus utama. Namun, riwayat FIR dapat penuh secara permanen dan setelah itu mengabaikan peminta baru yang sah, sehingga AC-3 tidak selalu terpenuhi.

- [x] Review independen terhadap diff dan AC-1 sampai AC-4 selesai.

## Major

### 🟠 Peminta FIR baru diabaikan permanen setelah riwayat penuh, `media.blood:154`
**Problem**: Setelah 16 SSRC peminta berbeda tercatat, setiap FIR dari peminta baru langsung menghasilkan `false`; tidak ada pengosongan, penggantian, atau pemulihan entri. Batas sumber pada provider tidak membatasi SSRC pengirim di dalam setiap bagian compound: satu sumber SRTCP yang sah dapat membawa banyak bagian FIR dengan SSRC peminta berbeda.
**Why it matters**: Peminta berikutnya yang sah tidak menambah `fir_count` dan tidak dapat memicu `RequestKeyframe`, bahkan setelah jeda 300 ms. Ini melanggar AC-3 dan dapat mencegah pemulihan video selama sisa sesi.
**Suggested fix**: Tetapkan kebijakan riwayat terbatas yang memungkinkan peminta baru diterima tanpa memperlakukan pengulangan yang masih relevan sebagai permintaan baru, serta selaraskan validasi identitas peminta compound dengan batas sumber transport. Tambahkan uji yang memenuhi batas lalu mengirim FIR dari peminta baru.

## Strengths

- Pengujian SRTCP loopback memeriksa autentikasi, replay, datagram terpotong, dan callback bersama dalam satu jalur nyata.
- Perhitungan RTT menguji putaran compact NTP dan mempertahankan sampel sebelumnya untuk laporan yang tidak relevan.

## Test coverage

Tes mencakup SR audio dan video, jadwal 499/500 ms, RTT, negosiasi, padding, dua peminta FIR, dan penolakan compound tidak valid. Kasus kapasitas riwayat FIR dan peminta berikutnya belum tercakup. `blood check` dan `blood test` lulus; tes melaporkan 77 lulus, termasuk 6 hasil cache.

---

# Review ulang, main, 2026-12-27

**Reviewed by**: GPT-6 Codex (produksi dan debug oleh Sol 6.2; tes dan dokumentasi oleh Astra 6.3)
**Scope**: 11 file, integrasi `a53944f..673431a`; perbaikan `0882923..673431a`
**Verdict**: Changes requested

## Summary

Perbaikan menyelesaikan penolakan permanen peminta FIR ke-17 dan menjaga entri terbaru dalam kapasitas terbatas. Namun, kebijakan pengusiran yang baru bertentangan dengan AC-3 dan rancangan spesifikasi 0009: pengulangan nomor terakhir dari peminta yang terusir dianggap baru. Temuan awal diselesaikan untuk penerimaan peminta baru, tetapi integrasi belum memenuhi kontrak deduplikasi.

## Major

### 🟠 FIR yang sama diterima kembali setelah peminta terusir, `media.blood:153`
**Problem**: Setelah 16 peminta berbeda tercatat, peminta baru menghapus entri terlama; saat peminta yang terhapus mengulangi nomor terakhirnya, `previous` adalah `.None`, sehingga baris 158 menganggapnya berubah. AC-3 pada `docs/specs/0009-laporan-rtcp-dan-permintaan-keyframe.md:23` dan rancangan pada baris 47 mengharuskan nomor terakhir per pasangan peminta dan sasaran diabaikan tanpa pengecualian kapasitas. README justru mendokumentasikan pengecualian baru itu.
**Why it matters**: Misalnya FIR nomor 7 dari peminta 1 hingga 17 untuk video yang sama, kemudian pengulangan nomor 7 dari peminta 1 setelah jeda 300 ms, menambah `fir_count` dan memicu `RequestKeyframe` meskipun bukan perintah baru. Pengulangan ini dapat menghasilkan keyframe yang tidak diperlukan dan menekan permintaan lain pada jeda bersama.
**Suggested fix**: Selaraskan pengelolaan identitas dan riwayat dengan kontrak AC-3, atau ubah spesifikasi secara eksplisit bila batas dan semantik pengusiran memang keputusan produk yang disetujui. Tambahkan uji untuk pengulangan peminta yang benar-benar terusir dan efek pada penghitung serta callback.

## Strengths

- Peminta baru tetap diterima ketika 16 slot terisi; duplikat yang masih tersimpan memperbarui urutan tanpa menambah penghitung.
- Tes regresi memakai compound SRTCP terproteksi untuk mengisi riwayat dan memeriksa peminta baru serta beberapa duplikat yang masih tersimpan.

## Test coverage

`BLOOD_NO_VERDICT_CACHE=1 blood test -k '0009 AC-3 BUG-001'` lulus 1/1 pada review ini. Tes menyentuh peminta 1 sebelum memasukkan peminta 17 sehingga peminta 2 yang terusir; tes tidak mengulangi peminta 2 dan karena itu tidak mendeteksi pelanggaran AC-3 di atas. Hasil pemeriksaan dan tes penuh tercatat pada laporan pengembangan, tetapi tidak dijalankan ulang dalam review terbatas ini.

---

# Review ulang akhir, main, 2026-12-27

**Reviewed by**: GPT-6 Codex (produksi oleh Sol 6.2; tes dan dokumentasi oleh Astra 6.3)
**Scope**: 11 file, integrasi `a53944f..00277e3`; perbaikan `4bed24b..00277e3`. Review terbatas pada dua temuan AC-3 yang terbuka.
**Verdict**: Approve

## Summary

Kedua temuan AC-3 diselesaikan. `last_fir` menyimpan nomor terakhir setiap SSRC peminta selama sesi, sehingga peminta baru diterima tanpa menghapus riwayat peminta sebelumnya. Tidak ditemukan temuan baru dalam pemeriksaan terbatas ini.

## Disposisi temuan

- **Peminta baru diabaikan setelah 16 entri — selesai.** `media.blood:151`–`152` memeriksa dan menyisipkan peminta tanpa batas 16 entri. Regresi `rtcp_tests.blood:259` memeriksa peminta ke-17 menghasilkan permintaan baru dan penghitung meningkat.
- **Pengulangan diterima setelah pengusiran — selesai.** Tidak ada pengusiran di `media.blood:143`; pencarian nomor terakhir pada baris 151 mengabaikan nomor yang sama. Regresi `rtcp_tests.blood:264` mengulangi peminta kedua setelah peminta ke-17 dan memeriksa tidak ada callback tambahan serta `fir_count` tetap 2. Ini sesuai AC-3 dan penyimpanan per pasangan pada `docs/specs/0009-laporan-rtcp-dan-permintaan-keyframe.md:23` dan `:47`.

## Strengths

- Pengisian riwayat regresi memakai compound SRTCP terproteksi; pengujian berikutnya juga memeriksa peminta lama, baru, dan kedua setelah jeda callback.
- README menjelaskan masa hidup riwayat yang baru. Memori bertambah sesuai jumlah SSRC peminta unik selama sesi, sebagaimana dicatat pada BUG-001.

## Test coverage

`BLOOD_NO_VERDICT_CACHE=1 blood test -k '0009 AC-3 BUG-001'` lulus 1/1 pada review ini. Review ini tidak menjalankan ulang rangkaian tes penuh; hasilnya tercatat pada laporan pengembangan.
