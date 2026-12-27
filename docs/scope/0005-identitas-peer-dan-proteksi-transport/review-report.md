# Review, main, 2026-12-27

**Reviewed by**: Sol (high), subagent independen `review-protection-1` (penulis kode dan tes Astra)

**Scope**: 14 berkas, `main` terhadap `origin/main` lokal, dari `a1055031b89ec0a55ccc3d119eb3597120b285f1` sampai `2bb7892ace97ba87fa4150c754be2698f7ac233d`

**Verdict**: Changes requested

## Summary

Kedua peran DTLS berbagi satu titik aktivasi setelah verifikasi identitas, pemasangan dua konteks dan persetujuan ICE. Jalur video, Opus dan SCTP memakai penyedia yang sama dalam uji loopback dan Chromium. AC-4 masih gagal pada pemeriksaan panjang umpan balik dalam laporan gabungan. Bentuk laporan pengirim juga perlu diperbaiki untuk interoperabilitas RTCP.

## Major

### 🟠 Statistik RR bisa berubah saat bagian TWCC rusak, `native/transport.c:361`

**Problem**: Untuk RTPFB format 15, `valid_control` hanya memeriksa panjang minimum 24 byte. Fungsi itu menerima bagian dengan delta terakhir terpotong jika panjang luar masih sesuai dan jumlah byte memenuhi batas minimum. Bila datagram sah dari peer juga memuat RR, `media.blood:105` menambah `rr_received` untuk gabungan yang rusak. Contoh pembanding ada di [skenario TWCC AC-3](../../specs/0012-estimasi-bandwidth-dan-batas-bitrate.md#skenario-uji). [Format TWCC §3.1](https://datatracker.ietf.org/doc/html/draft-holmer-rmcat-transport-wide-cc-extensions-01#section-3.1)

**Why it matters**: AC-4 mewajibkan kontrol rusak mempertahankan statistik laporan dan riwayat penerimaan. Pemeriksaan ukuran luar saja belum memenuhi batas itu.

**Suggested fix**: Periksa konsistensi jumlah status, panjang chunk, delta dan padding untuk TWCC sebelum menerima seluruh datagram. Tambahkan pengujian RR gabungan dengan TWCC utuh serta terpotong, lalu pastikan laporan sah berikutnya tetap dihitung. Perhitungan bandwidth tetap bisa mengikuti scope 0012.

### 🟠 Laporan pengirim berkala kehilangan SDES CNAME, `media.blood:69`

**Problem**: `report` mengirim SR tunggal 28 byte setiap kali sumber memenuhi jadwal. Jawaban SDP menyebut CNAME yang sama untuk kedua sumber di `sdp_answer.blood:4`. Pada jalur RTCP berkala, pengirim juga perlu menyertakan SDES berisi CNAME di datagram yang sama. [RFC 3550 §6.1](https://datatracker.ietf.org/doc/html/rfc3550#section-6.1) dan [RFC 5506 §4](https://datatracker.ietf.org/doc/html/rfc5506#section-4)

**Why it matters**: Chromium membaca SR tunggal dalam pengujian, tetapi penerima yang mensyaratkan RTCP gabungan dapat membuangnya. Penerima itu kehilangan acuan waktu audio dan video meskipun SRTP berhasil.

**Suggested fix**: Pertahankan SR dasar 28 byte per sumber. Tambahkan SDES untuk SSRC yang sama dan CNAME yang cocok dengan SDP sebelum memproteksi keseluruhan datagram. Periksa hasil yang dibuka peer untuk audio dan video, termasuk panjang bagian, padding dan penghitung muatan.

### 🟠 Cabang antrean dan penghitung kiriman belum memiliki uji regresi, `media.blood:23`

**Problem**: Uji Blood menguji batas ukuran saat sesi masih `Bound`. Probe Chromium mengantrekan 50 paket secara bertahap dan memeriksa penerimaan minimal dua paket serta keberadaan SR. Keduanya melewatkan antrean penuh, jalur UDP sibuk di `media.blood:39`, dan ketepatan penghitung ketika sebagian paket dibuang. Tidak ada asersi positif atas `sr_attempts` atau nilai SR hasil `record_send` di `video.blood:117`.

**Why it matters**: Aplikasi bergantung pada `QueueFull` dan statistik kiriman yang dijelaskan README. Regresi yang menggeser urutan antrean, menghitung paket terbuang atau menyertakan header dalam jumlah oktet masih bisa meluluskan uji saat ini.

**Suggested fix**: Tambahkan uji dua peer dengan audio aktif. Isi 64 slot sebelum `poll`, periksa penolakan paket ke-65 dan pemakaian ulang slot. Gunakan hasil kirim soket terkontrol untuk menguji kiriman tertunda dan sukses. Cocokkan isi SR kedua sumber dengan paket yang benar-benar terkirim, termasuk pada batas 499 dan 500 ms.

## Strengths

- `session.blood:374` menangani pertukaran DTLS yang selesai lebih dahulu dan menunda pembuatan SCTP sampai jalur terkonfirmasi. Uji dua peer mencakup kedua urutan serta kedaluwarsa izin.
- `native/transport.c:248` memasang kedua konteks secara bersamaan setelah pembuatan berhasil. Jalur gagal membersihkan bahan sementara dan melepas konteks yang sudah dibuat.

## Test coverage

Penilaian independen berdasarkan diff, isi 14 berkas, [spesifikasi 0005](../../specs/0005-identitas-peer-dan-proteksi-transport.md), spesifikasi 0003 dan 0004, serta [bukti runtime pengembang](development-report.md). Penilaian ini membedakan bukti yang tersimpan dalam repositori dari pemeriksaan sementara pengembang.

| Kriteria | Penilaian | Bukti |
| --- | --- | --- |
| AC-1 | PASS | Dua peran terhubung di Chromium. Pengujian fragmen terbalik, pengulangan, kehilangan rangkaian awal dan kehilangan rangkaian terakhir melengkapi pemeriksaan tenggat pada loopback. |
| AC-2 | PASS | `secure` memeriksa sidik sebelum pemasangan. Uji Chromium memeriksa sidik keliru di dua peran. Uji C memeriksa sertifikat absen, kegagalan profil dan konteks kedua. Uji peristiwa aplikasi untuk enam kombinasi kegagalan tercatat pada salinan sementara pengembang. |
| AC-3 | PASS untuk proteksi | Vektor penyedia, dua SSRC melewati putaran nomor urut, piksel video, penerimaan Opus, statistik SR Chromium dan balasan SCTP mendukung jalur terlindungi. Bentuk SR reguler dan cakupan cabang pengiriman memerlukan perbaikan di atas. |
| AC-4 | FAIL | Uji yang ada mencakup alamat, izin, arah, duplikasi, umur 63/64, batas 16 sumber dan SDES terpotong. Pemeriksaan struktur TWCC pada datagram gabungan belum lengkap. |

**Handoff**: FAIL. Developer memperbaiki tiga temuan Major dari `2bb7892ace97ba87fa4150c754be2698f7ac233d`, lalu Reviewer memeriksa ulang revisi terintegrasi sebelum tahap uji independen. Tahan integrasi revisi ini sampai pemeriksaan ulang lulus.
