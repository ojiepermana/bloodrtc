# Verifikasi 0031 di macOS arm64

Astra menyusun [kontrak](../../specs/0031-frame-h264-dari-paket-srtp.md) setelah pemeriksaan arsitektur Astra dan pemeriksaan silang Sol. Subagen Sol mengerjakan kode dan tes dalam tugas terkoordinasi. Subagen Sol lain memperbaiki [benturan nama di adapter tes](bugs/BUG-001.md). Identitas dan tingkat penalaran pekerja diperiksa melalui metadata host Codex. Sesuai permintaan pengguna, seluruh pekerjaan menunggu satu commit sesudah tes akhir dan Graphify.

Astra menjalankan ulang perintah berikut dengan Blood 0.0.23 pada macOS 27.3.1. Setiap baris yang lulus menghasilkan kode 0.

| Kriteria | Pemeriksaan | Hasil |
| --- | --- | --- |
| AC-1 sampai AC-3 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` | Lulus 170/170 termasuk 11 tes 0031. Tag, replay, sumber, padding, byte Annex B, urutan, batas waktu, ukuran, tutup dan kepemilikan sesuai. |
| AC-4 | `tests/e2e/input-macos.sh` | Pilihan 256 ditolak sebelum tawaran. Host menerapkan 17 dan 42 di dua sesi. Viewer mencocokkan IDR pada 90000, gambar P pada 93000 dan konfirmasi setiap nomor. Direktori sesi hanya berisi offer, request dan answer. |
| AC-4 | FFmpeg lokal dengan `-xerror -f h264 -i pipe:0 -vf scale=1:1 -pix_fmt rgb24 -f rawvideo pipe:1` | Dekode terpisah dari byte acuan Viewer. IDR 69 byte menghasilkan fe0000. Gambar P 107 byte untuk 17 menghasilkan 0000ff dan 48 byte untuk 42 menghasilkan 018001. FFmpeg tidak terlibat dalam sesi. |
| AC-5 | `scripts/receiver-test.sh`, `scripts/session-test.sh`, `scripts/video-test.sh` | Satu Connected per sisi, SRTP PT 96 dan SRTCP RR diterima. Lulus 19/19 tes sesi dan 27/27 tes video termasuk tes baru yang cocok dengan filter receiver. |
| AC-5 | `scripts/package-test.sh` | 167/167 dan klien eksternal lulus. |
| AC-5 | `node scripts/browser-ipv4.mjs --host --release` | Chromium 161.0.8219.4, 2/2, piksel AB, pong:17 dan penolakan control. Kedua port dapat dipakai kembali. Run a322ccb4-eef2-4860-8d83-a7ea033111c2. |
| AC-5 | `node scripts/browser-ipv4.mjs` | 38/38 termasuk pencabutan dan kedaluwarsa persetujuan. Run b05b1d8c-9b2e-4e33-bcef-67399a698074. |

## Perbaikan setelah ulasan pertama

Peninjau meminta cakupan untuk dua cabang. Sol menambahkan tes izin ICE yang habis sesaat sebelum pengambilan, FU-A tepat 4 MiB dan satu byte lebih, serta penolakan gambar lain, byte berubah, waktu atau flag salah pada Viewer. Astra memperjelas urutan hasil BUG-001. Kode produksi tetap sama. Astra mengulang tujuh perintah Blood dan skrip lokal di atas. Semuanya keluar dengan kode 0, kini 173/173 di workspace dan 169/169 di paket. Dua sesi, klien eksternal, receiver, 19 tes sesi dan 27 tes video tetap lulus. Hasil Chromium pada tabel berasal dari verifikasi awal. Tester mengulanginya setelah ulasan kedua.
