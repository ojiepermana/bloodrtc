# 0010 · Hasil uji pengiriman ulang melalui RTX

**PASS untuk AC-1 sampai AC-4 dan regresi TEST-001.** Penguji independen `test10` memeriksa perubahan `43f27f0..f633113` pada `main` dengan direktori kerja bersih. Lingkungan memakai macOS 27.3.1 arm64, Blood 0.0.23, Apple Clang 21.0.0 dan UDP IPv4 lokal.

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood check` | Lulus | 0 |
| `blood lint` | Saran `large_copy_struct` untuk `VideoFrame` (72 byte, ambang 64) | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 85/85 lulus, termasuk tujuh uji RTX | 0 |
| `scripts/video-test.sh --main10` | 6/6 lulus, termasuk dua uji penerima RTX dan dekode Main10 PT 110, 128×96, Y=513 | 0 |
| `cc -std=c11 -I.rtc-deps/include -Wall -Wextra -Werror scripts/transport_test.c -L.rtc-deps/lib -lsrtp2 -lssl -lcrypto -lz -o .blood/transport_test` | Kompilasi berhasil | 0 |
| `.blood/transport_test` | 5/5 lulus | 0 |
| `node scripts/browser-ipv4.mjs` (Leader) | Chromium 161.0.8219.4, 30/30 lulus | 0 |

Leader menjalankan regresi Chromium pada kode yang kemudian masuk ke `5add18e` dan `ea30c2e`. Penguji memeriksa 30 hasil PASS dan memastikan berkas Blood, kode native dan skrip browser identik antara `ea30c2e` dan `f633113`. Bukti OSN berasal dari penerima yang membuka SRTP. Uji batas waktu dan beban memakai waktu, RTT dan penundaan antrean terkendali.

## Hasil menurut [spesifikasi 0010](../../specs/0010-pengiriman-ulang-melalui-rtx.md)

| Kriteria | Harapan | Pengamatan |
| --- | --- | --- |
| AC-1 | Pilih PT RTX terendah dengan `apt` yang cocok dan pertahankan PLI tanpa RTX. | Video PT 108 memperoleh RTX 109 dari pilihan 111 dan 109 serta grup FID. Dengan `apt=96`, RTX dan NACK umum nonaktif. PLI menghasilkan `RequestKeyframe`. |
| AC-2 | Hanya NACK sah untuk SSRC video asli menghasilkan RTX dengan identitas sendiri, OSN dan muatan asal serta TWCC baru bila aktif. | SSRC audio, RTX, asing, paket rusak dan replay diabaikan. Penerima membaca OSN 65535, 0, 1 pada SSRC RTX dengan urutan tersendiri, muatan cocok, timestamp 12345 dan marker pada paket terakhir. TWCC berubah dari 100–102 ke 103–105. Pada TEST-001 tanpa TWCC, OSN 513 mengikuti header 12 byte atau 20 byte dengan playout delay. Nomor RTX 177, muatan, timestamp dan marker cocok. Urutan dan riwayat TWCC tetap. |
| AC-3 | Minta keyframe untuk riwayat hilang atau kedaluwarsa. Tahan duplikat dan batasi kiriman tanpa permintaan palsu. | Pada RTT 20 ms, duplikat tertahan pada 12 ms dan terkirim pada 13 ms. Umur 2000 ms diterima. Umur 2001 ms dan slot tertimpa memicu keyframe. Batas 16, 24, 24 dan 40 paket berlaku sesuai kondisi. Utang penuh menghentikan pemeriksaan tanpa keyframe. |
| AC-4 | UDP gagal mempertahankan total sukses, kredit dan riwayat TWCC. NACK berikutnya dapat berhasil. | Soket menolak broadcast. Total RTX tetap nol, kredit 100 byte dan sampel 6 kosong. Percobaan berikutnya mencatat satu RTX 34 byte pada sampel 7 dan menyisakan 66 byte kredit. |
