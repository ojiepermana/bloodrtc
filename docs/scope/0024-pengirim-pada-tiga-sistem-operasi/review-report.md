# Review, main, 2026-12-28

**Reviewed by** Sol (penulis Astra)

**Scope** 23 berkas, main pada `b54042f773c7fa47b68f4a6708294afa70318420` terhadap origin/main pada `76d91a8bb530ae8392cc1d912851cb1f758e9747`

**Verdict** Approve with nits

## Summary

Perubahan ini menambahkan jam untuk menghitung umur persetujuan selama tidur sistem, penanganan interupsi dan pengukuran enam siklus sesi dalam satu proses. Saya meninjau seluruh diff termasuk penyedia Windows, tautan FFI, hasil lintas kompilasi, laporan dan graf. Penerimaan ulasan ini terbatas pada pengirim macOS sesuai arahan pengguna. Linux dan Windows ditunda dan syarat tiga sistem tetap terbuka.

## Minor

### 🟡 Nama antarmuka membatasi pengujian dua keluarga alamat, `scripts/browser-ipv4.mjs:745`

**Problem** Pemilihan IPv4 dan IPv6 hanya mempertimbangkan nama dengan awalan `en`, `eth` atau `wlan`. Perintah `--dual` dalam panduan Windows akan menolak antarmuka bernama `Ethernet` atau `Wi-Fi` walau kedua alamat tersedia.

**Why it matters** Uji berhenti sebelum Chromium mencoba jalur LAN. Hasil tersebut dapat disalahartikan sebagai ketiadaan jaringan. Pada macOS, pengujian yang dicatat memakai antarmuka yang lolos filter ini.

**Suggested fix** Saat melanjutkan Windows, gunakan satu fungsi pemilih antarmuka untuk kedua keluarga. Beri opsi memilih nama antarmuka secara eksplisit dan uji dengan contoh nama Windows serta macOS.

### 🟡 Uji penangguhan hanya menggeser jam maju, `scripts/video-test.sh:462`

**Problem** Uji menambah umur izin 31 detik. Cabang pada `ice.blood:261` juga menangani kegagalan pembacaan dan nilai yang mundur. Uji migrasi memeriksa batas jam media, sementara pengujian dengan jam media beku hanya memakai jalur aktif.

**Why it matters** Regresi yang mengabaikan waktu verifikasi calon saat promosi atau yang menerima pembacaan jam gagal masih bisa lolos uji penangguhan saat ini.

**Suggested fix** Pada fixture terisolasi, simulasikan nilai nol dan waktu mundur sesudah sesi tersambung. Periksa pemutusan satu kali dan antrean tertahan. Uji juga bahwa promosi membawa waktu verifikasi calon saat jam media berhenti.

## Strengths

* Pengukuran deskriptor dilakukan ketika proses pengirim masih hidup. Pengikatan ulang port dan pembukaan sesi berikutnya menguji dampak pelepasan secara langsung.
* Chromium memeriksa dua warna, nada Opus dan balasan pesan. Probe memeriksa statistik serta perubahan batas melalui API publik.
* Laporan mencatat perbedaan antara tautan biner Windows dan eksekusi langsung. Batas pengujian LAN satu host dan penangguhan penjadwal juga jelas.

## Test coverage

Saya menjalankan uji validator bukti dengan Node dan hasilnya lulus. Saya memeriksa keterhubungan graf serta keberadaan simbol jam pada Blood dan C. Bukti pengembangan macOS mencakup kedua peran DTLS, tiga profil video, gangguan penulisan, interupsi, kedaluwarsa izin, migrasi, penutupan dari callback dan pemulihan setelah gagal.

Ulasan ini memakai [hasil pengembangan macOS](development-report.md) untuk bukti runtime pengirim. Uji akhir macOS dijalankan terpisah oleh penguji. Port Windows memiliki fixture socket, callback dan pegangan. Bukti eksekusi Windows serta build langsung MSVC masih tertunda sesuai [laporan port](windows-cross.md).
