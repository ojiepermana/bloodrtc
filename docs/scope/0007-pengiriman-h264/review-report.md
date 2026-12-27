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
