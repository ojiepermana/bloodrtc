**Verdict akhir: Approve** — BUG-001 dan BUG-002 telah diverifikasi; riwayat review tetap tersedia di bawah.

# Review, main, 2026-12-27

**Reviewed by**: GPT-6 (author: Sol 6.2 produksi, Astra 6.3 pengujian)
**Scope**: 11 berkas, main terhadap d5a3652
**Verdict**: Changes requested

## Summary

Perubahan menambahkan parameter SPS/PPS ke pengiriman H.264 dan membuktikan pemaketan melalui penerima SRTP serta Chromium. Jalur pemecahan dan penggabungan parameter diuji dengan baik, tetapi cabang baru yang menolak parameter rusak dan menghitung kebutuhan antrean belum memiliki pengujian perilaku. Kedua cabang itu menentukan apakah frame diterima secara utuh.

- [x] Review independen selesai.

## Major

### 🟠 Penolakan header parameter tidak diuji, `video.blood:169`
**Problem**: Validasi baru menolak SPS/PPS dengan tipe NAL salah atau forbidden bit terpasang, tetapi pengujian hanya mengirim pasangan yang valid atau tidak lengkap. Tidak ada uji pasangan lengkap yang rusak maupun pemeriksaan keadaan setelah penolakan.
**Why it matters**: Regresi pada cabang ini dapat menerbitkan parameter rusak atau mengubah antrean dan nomor urut untuk frame yang seharusnya ditolak sebagai `InvalidFrame`.
**Suggested fix**: Uji SPS dan PPS rusak secara terpisah pada sesi terhubung, termasuk forbidden bit, dan pastikan `InvalidFrame`, antrean, dan nomor urut tetap sesuai kontrak.

### 🟠 Reservasi antrean untuk parameter tidak diuji pada batas, `video.blood:176`
**Problem**: Hitungan baru memasukkan satu STAP-A atau seluruh fragmen SPS/PPS sebelum memeriksa batas 2048 paket, tetapi pengujian hanya memakai antrean yang jauh di bawah kapasitas. Tidak ada kasus ketika tambahan parameter membuat frame melampaui kapasitas atau batas per frame.
**Why it matters**: Kesalahan hitung pada batas dapat menyebabkan `QueueFull` atau `FrameTooLarge` salah, atau memungkinkan sebagian frame diterbitkan saat seharusnya ditolak utuh.
**Suggested fix**: Uji batas tepat muat dan satu paket melampaui kapasitas, termasuk parameter yang terfragmentasi, dan periksa jumlah paket, antrean, serta nomor urut sebelum dan sesudah penolakan.

## Strengths

- Penerima terpisah membuka SRTP dan memeriksa isi serta rekonstruksi FU-A, marker, timestamp, SSRC dan perputaran nomor urut.
- Uji Chromium menggunakan SPS/PPS terpisah dan IDR terfragmentasi, sehingga memeriksa interoperabilitas decoder selain bentuk paket.

## Test coverage

Negosiasi profil, format Annex B dan AVCC, ekor rusak, STAP-A, parameter terpisah, FU-A, serta marker dan nomor urut dicakup. Cabang validasi parameter rusak dan batas reservasi antrean baru belum dicakup. Review ini menggunakan bukti pengujian pada laporan pengembangan; pengujian tidak dijalankan ulang.


## Verifikasi perbaikan, 2026-12-27

**Reviewed by**: GPT-6 (author: Sol 6.2 produksi, Astra 6.3 pengujian)
**Scope**: 4 berkas, perubahan 8377900 terhadap 9ce96eb; verifikasi BUG-001 dan BUG-002
**Verdict**: Approve

Kedua temuan sebelumnya terselesaikan oleh pengujian perilaku. Tidak ada temuan baru dalam lingkup verifikasi ini.

- **BUG-001 — selesai**: Empat kombinasi menguji tipe salah dan forbidden bit untuk SPS maupun PPS. Setiap penolakan memeriksa `InvalidFrame`, nomor urut, panjang antrean, dan byte paket yang sudah menunggu.
- **BUG-002 — selesai**: SPS terfragmentasi menguji kebutuhan 2049 paket, tepat 2048 paket, dan penolakan ketika satu slot telah digunakan. Pengujian memeriksa kesalahan, nomor urut, panjang antrean, dan penerimaan setelah antrean dikosongkan.

**Cakupan pengujian**: `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0007` dijalankan ulang: 4/4 lulus. Perubahan produksi tidak diperlukan untuk kedua temuan tersebut.
