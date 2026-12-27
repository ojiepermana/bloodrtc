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
