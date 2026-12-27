# Verifikasi migrasi alamat peer

Tugas migration pada main dari b09540e. Developer dev19 Sol 6.2 high mengerjakan ICE dan sesi dalam tugas terkoordinasi. Pemimpin Astra 6.3 medium menulis tes, memperbarui README dan menjalankan verifikasi. Metadata Codex mengonfirmasi kedua model.

| Kriteria | Pengamatan |
| --- | --- |
| AC-1 | ClientHello dini B diabaikan dan A menyelesaikan DTLS. Saat B sudah terverifikasi, B menyelesaikannya meski A juga mencoba. Hanya pemenang menerima RTP setelah respons tertunda. |
| AC-2 | Selama balasan balik tertahan, ping pertama mendapat balasan di A. Sesudah balasan sah, empat paket frame kedua tiba di B. |
| AC-3 | Tes mencakup penggusuran calon kesembilan, penolakan 403, penggunaan ulang alamat, batas tepat 30.000 ms, persetujuan awal dan SRTCP dari jalur lama. Pesan DTLS lewat jalur lama tidak diterima selama 150 ms dan berhasil saat datagram diteruskan lewat jalur aktif. |
| AC-4 | Untuk kedua arah IPv4 dan IPv6, Chromium mendekode merah dan biru. Delapan nomor RTP berurutan memakai SSRC sama. Satu Connected, satu pembukaan kanal, dua balasan dan port bebas setelah penutupan. |

Pada macOS arm64, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (127/127), `blood lint ice.blood session.blood migration_tests.blood` dan `node scripts/browser-ipv4.mjs --migration --release` keluar 0. Chromium 161.0.8219.4, run a708c406-3baf-4fc0-8627-8c06a50c746a. Relay lokal mengganti keluarga IP pada sisi pengirim. Batas waktu diuji dengan jam yang dipasok tes. Uji awal mencampur waktu verifikasi masa depan dengan jam nyata, lalu dikoreksi memakai jam monoton yang sama.

## Perbaikan setelah ulasan

[BUG-001](bugs/BUG-001.md) direproduksi dan diperbaiki oleh tim. dev19fix Sol 6.2 high menangani sumber, Astra menambah regresi. Fragmen Hello disimpan per jalur dengan batas 16.372 byte isi dan satu fragmen per record. Validasi terpisah memakai OpenSSL sebelum memilih jalur. Pada sumber akhir, pemeriksaan Blood, 127 tes tanpa cache dan lint untuk empat berkas Blood yang berubah lulus. `node scripts/browser-ipv4.mjs --migration` keluar 0 dengan hasil yang sama untuk kedua arah, run e1662a86-f4ca-48ed-a57a-fea8a47142b8.

## Pertukaran cookie pada klien DTLS

dev19cookie Sol 6.2 high memperbaiki [BUG-002](bugs/BUG-002.md). Pemimpin Astra menulis uji sesi dengan server OpenSSL pada calon terverifikasi. Setelah perubahan, `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (127/127), `scripts/session-test.sh` (11/11) dan `node scripts/browser-ipv4.mjs --migration --release` (2/2, run c52ae2b0-0e8c-4402-9b34-76a6b68c96ed) keluar 0. AC-1 mencakup pengirim sebagai klien dan server.

## Beberapa pesan dalam satu record

dev19record Sol 6.2 high memperbaiki [BUG-003](bugs/BUG-003.md). Astra mereproduksi kegagalan dan menambah dua skenario pada [uji migrasi](../../../migration_tests.blood), termasuk urutan fragmen terbalik. Pada sumber terbaru, ServerHello dapat berbagi record dengan Certificate. Batas 16.372 byte berlaku untuk isi Hello beserta pesan lanjutan dalam record hasil perakitan.

`blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (128/128), lint empat berkas Blood (0 temuan), `scripts/session-test.sh` (11/11 termasuk cookie) dan `node scripts/browser-ipv4.mjs --migration --release` (2/2, run 88e96750-6122-4689-8325-c5683026361f) keluar 0.
