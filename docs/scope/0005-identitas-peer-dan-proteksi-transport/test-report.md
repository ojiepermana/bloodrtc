# 0005 · Hasil uji identitas peer dan proteksi transport

**PASS untuk AC-1 sampai AC-4 · 27 Desember 2026 (UTC).** Kedua mode Blood masing-masing meluluskan 60 tes, termasuk 11 tes 0005. Kelima kelompok uji C lulus. Chromium meluluskan 26 dari 26 skenario pada setiap mode, tanpa kegagalan atau skenario yang dilewati.

## Revisi dan lingkungan

`test-protection-1` (Sol, medium) menjalankan ulang rencana uji secara independen pada `main` di `708db0e62101bba40ba303517682b48bae907300`. Direktori kerja bersih saat mulai, termasuk pemeriksaan berkas tak terlacak. Selisih terhadap titik temu lokal `origin/main` di `a1055031b89ec0a55ccc3d119eb3597120b285f1` mencakup delapan komit dan 19 berkas. Sejak revisi `d61ca07e5c36d094decb1e7420e2d7bad31b9290` yang [ditinjau ulang](review-report.md), hanya [scope](../0005-identitas-peer-dan-proteksi-transport.md) dan laporan tinjauan yang berubah. Pengujian ini memakai rangkaian yang sudah tersedia dan dua pemeriksaan sementara dari [verifikasi pengembang](development-report.md) serta tinjauan ulang.

macOS 27.3.1 arm64, Apple Clang 21.0.0, Blood 0.0.23, Node.js 26.15.1, Chromium 161.0.8219.4. Dependensi lokal memakai OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0. Pengujian IPv4 berjalan pada satu komputer melalui loopback dan alamat LAN lokal. Cakupan interoperabilitas terbatas pada Chromium dan kombinasi penyedia ini.

## Eksekusi

| Perintah dari akar paket | Hasil | Kode keluar |
| --- | --- | --- |
| `blood guide`, `blood guide std`, `blood guide list` | Ketiga panduan tersedia | 0 masing-masing |
| `blood check`, `blood lint` | Paket valid, 0 temuan lint | 0 masing-masing |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 60 dipilih, 60 dijalankan, 60 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --release --engine native` | 60 dipilih, 60 dijalankan, 60 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k 0005` | 11 dari 11 lulus, bagian dari 60 tes | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror -fsyntax-only native/transport.c native/sctp.c` | Sintaks C lulus | 0 |
| `node --check scripts/browser-ipv4.mjs` | Sintaks JavaScript lulus | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi lulus | 0 |
| `.blood/transport_test` | 5 dari 5 kelompok lulus | 0 |
| `node scripts/browser-ipv4.mjs` | 26 dari 26 lulus, port dapat diikat ulang di semua skenario, ID `74ed4577-3ce6-4333-8908-6022764e7b3b` | 0 |
| `node scripts/browser-ipv4.mjs --release` | 26 dari 26 lulus, port dapat diikat ulang di semua skenario, ID `a5a544a6-d529-41e2-9e0d-9caa699d2242` | 0 |

Blood memakai penyimpanan pengguna dan memperingatkan bahwa direktori lokal `.blood` diabaikan untuk penyimpanan ruang kerja. Semua tes Blood mencatat 0 gagal, 0 dilewati dan 0 ditolak. Kedua proses Chromium berjalan bersamaan dengan berkas probe terpisah.

## Kriteria penerimaan

| [Kriteria](../../specs/0005-identitas-peer-dan-proteksi-transport.md) | Hasil yang diharapkan | Pengamatan |
| --- | --- | --- |
| AC-1 · PASS | Kedua peran DTLS 1.2 pulih setelah gangguan pertukaran dan mengaktifkan sesi sekali. | `wire/fragments` membalik dan mengulang fragmen ClientHello. Di `wire/lostFlight`, perantara membuang satu datagram dan mencatat dua ServerHello. Keduanya menghasilkan satu `Connected`, dua gambar AB dan balasan kanal. Uji C pulih setelah kehilangan rangkaian terakhir server. Di dua soket lokal, DTLS dan izin ICE dapat selesai dalam kedua urutan. Izin yang kedaluwarsa memberi `ConsentExpired`. ClientHello yang datang setelah tenggat tidak mengaktifkan sesi kembali. Aplikasi menerima satu `HandshakeTimeout` lalu `Closed`. |
| AC-2 · PASS | Kesalahan identitas, profil atau pemasangan konteks menghentikan sesi sebelum aplikasi menerima data. | `wire/mismatch` dan `wire/activeMismatch` menghasilkan `IdentityMismatch`, tanpa `Connected`, gambar, pembukaan kanal atau pesan. Uji C memeriksa sertifikat yang absen serta memastikan profil yang berbeda dan kegagalan konteks kedua menahan I/O tanpa menyisakan konteks parsial. Enam kombinasi tambahan di bawah menguji alasan putus pada tingkat aplikasi. |
| AC-3 · PASS | Peer membuka video dan audio melalui SRTP, laporan melalui SRTCP serta data SCTP melalui DTLS. | Dalam `wire/bundle` dan `wire/activeBundle`, tiap mode menerima dua gambar AB, 50 paket Opus, laporan kedua sumber dan satu balasan kanal. Uji C mencocokkan vektor keluaran SRTP dan SRTCP serta memeriksa putaran nomor urut di kedua arah. Peer membuka laporan gabungan dari kedua sumber. |
| AC-4 · PASS | Kontrol rusak, berulang, kedaluwarsa atau dari jalur yang belum berhak tidak mengubah sesi maupun hitungan laporan. | Sebelum izin, dari port lain, dengan tag rusak atau arah terbalik, hitungan RR tetap 0. RR sah pertama menaikkan hitungan ke 1 dan salinannya mempertahankan 1. Umur 63 diterima dan 64 ditolak. SDES terpotong tidak menggeser jendela. Sumber ke-17 tidak menggusur riwayat 16 sumber aktif. Pengiriman RR tidak menghasilkan peristiwa aplikasi. |

## Tindak lanjut tinjauan

- [BUG-001](bugs/BUG-001.md) lulus uji ulang. Laporan gabungan dengan delta TWCC terpotong mempertahankan hitungan RR di 0. Gabungan sah menaikkannya menjadi 1, duplikat mempertahankan 1 dan laporan sah berikutnya tetap diterima.
- [BUG-002](bugs/BUG-002.md) lulus uji ulang. Untuk audio dan video, peer membuka SRTCP 62 byte menjadi 48 byte SR dan SDES. SSRC, CNAME, panjang, penanda akhir serta jumlah paket dan oktet sesuai harapan.
- [BUG-003](bugs/BUG-003.md) lulus tiga tes regresi. Antrean menerima 64 paket, menolak paket ke-65 dengan `QueueFull` dan dapat dipakai lagi setelah dikosongkan. Simulasi hasil I/O mengecualikan paket yang dibuang dari laporan. Jumlah percobaan laporan tetap 1 pada 499 ms dan menjadi 2 pada 500 ms.

Dua pemeriksaan tambahan memakai salinan sementara di luar paket. Keduanya menguji cabang yang dijelaskan dalam laporan sebelumnya.

| Perintah pada salinan sementara | Hasil | Kode keluar |
| --- | --- | --- |
| `BLOOD_NO_VERDICT_CACHE=1 blood test -k acceptance_faults --engine native` | 1/1 lulus. Pada kedua peran, sertifikat absen menghasilkan `IdentityMismatch`. Profil berbeda dan kegagalan konteks penerima menghasilkan `Protection`. Keenam sesi ditutup tanpa koneksi aplikasi. Pengiriman teks dan audio setelah penutupan ditolak. | 0 |
| `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test -k explicit_padding --engine native`, lalu tes yang sama dengan `--release` | Pemeriksaan lulus, 1/1 tes lulus per mode. Dengan bit P aktif, delta pendek sah menghasilkan satu RR, delta terpotong mempertahankan 1 dan RR sah berikutnya menaikkan hitungan menjadi 2. | 0 masing-masing |

Temuan minor padding TWCC lulus pada kedua mode di salinan sementara. Cakupan permanen pada revisi yang diuji masih terbatas pada penyelarasan implisit. Ketiga temuan utama selesai. Tahap dokumentasi dapat dilanjutkan.
