# Uji akhir 0039 · split

Subagen Tester menjalankan seluruh perintah di bawah pada macOS 27.3.1 arm64 dengan Blood 0.0.23 dan CMake 4.5.1 di PATH. Sumber yang diuji adalah diff main dari `3474e15193be3c87e89ffaa20e59a513a688221a` dengan sidik jari ulasan `5957053d946b47e82c37b8303626222cee1ba0f7f2eee60536d7ebf169010057`. Semua perintah lulus pada percobaan pertama.

| Kriteria | Perintah | Hasil yang diperiksa | Kode keluar |
| --- | --- | --- | --- |
| AC-1–4 | `tests/e2e/split-macos.sh` | Dua tata letak lulus sampai sesi desktop dan sambung ulang. Rincian di bawah. | 0 |
| AC-5 | `blood check` | Workspace kembali memakai anggota lokal dan lolos pemeriksaan. | 0 |
| AC-5 | `BLOOD_NO_VERDICT_CACHE=1 blood test` | 212/212 lulus, 0 dilewati. | 0 |
| AC-5 | `tests/e2e/desktop-macos.sh` | Lulus konversi AVCC, penolakan versi, jeda decoder 705 ms, gambar terlambat, piksel atau konfirmasi salah, kegagalan pelepasan, penutupan dan penolakan tangkapan. | 0 |
| AC-5 | `scripts/session-test.sh` | 22/22 lulus, termasuk penggunaan ulang port 0029 yang sempat gagal saat pengembangan. | 0 |
| AC-5 | `scripts/video-test.sh` | 28/28 lulus. | 0 |
| AC-5 | `node scripts/browser-ipv4.mjs --host` | Chromium 161.0.8219.4 lulus 2/2. Kanal input menghasilkan dua gambar AB dan `pong:17`. Host menolak kanal salah tanpa balasan. Port dapat dipakai lagi pada kedua kasus. | 0 |

## Bukti pemisahan

**AC-1.** Tiga repo Git sementara memakai HOME, direktori sementara dan cache terpisah. Dengan cache putusan dinonaktifkan, RTC lolos pemeriksaan dan 201/201 tes. Penyiapan native memverifikasi arsip OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0 serta keberadaan tiga lisensi. Pemeriksaan akses membaca manifes sendiri dan menolak daftar isi induk, penanda induk serta manifes aplikasi lain.

**AC-2.** Host dan Viewer mengunci SHA RTC yang sama di setiap baris. Kedua revisi berisi tree paket `54aee26c8992bdf8078ce23500b06fecb9a2bc8e`. Pemeriksaan lock menemukan `.Stdio`, izin FFI dan callback UI `blood_ui_live_relayout_cb`. Tes dan build dengan `--frozen` mempertahankan lock. Perbandingan Git atas sumber aplikasi di luar manifes dan lock bersih.

| Letak RTC | SHA lokal RTC | Host | Viewer |
| --- | --- | --- | --- |
| Akar | `46e137f7c1ba8cea7fb522dd618d2e853cc8240a` | 6/6 | 11/11 |
| `packages/rtc` | `44696521793a00b62478fba21d9d61a14c124e06` | 6/6 | 11/11 |

**AC-3.** Pada kedua tata letak, biner arm64 hasil build mandiri menjalankan sesi IPv4 loopback. Host menerapkan 17 lalu 42 pada sesi baru. Viewer memverifikasi konfirmasi dan piksel H.264 di Metal 120 × 80 untuk setiap nomor. Pemeriksaan proses dan pustaka lulus tanpa Python. Skrip mencatat 12 pemakaian ulang port UDP. Direktori sesi normal hanya berisi offer, request dan answer SDP.

**AC-4.** RTC 0.1.0 memakai kontrak aplikasi v1 terpisah. Tes Host dan Viewer mencocokkan pilihan `[1, 1, 17]` dan balasan `[1, 2, 17]`. Viewer menolak jawaban asing. Host menolak tawaran asing dengan `expected desktop SDP v1` sebelum membuat jawaban dan versi pesan asing dengan `expected choice v1` sesudah gambar awal 00. Kedua kasus berhenti tanpa penerapan pilihan atau konfirmasi.

**AC-5.** [Petunjuk RTC](../../../packages/rtc/README.md#revisi-git-mandiri-pada-macos-arm64), [Host](../../../apps/desktop/host/README.md#build-mandiri-pada-macos-arm64) dan [Viewer](../../../apps/desktop/viewer/README.md#build-mandiri-pada-macos-arm64) memuat cara menyiapkan dependensi, memilih SHA bersama dan memulihkan manifes serta lock yang lulus. Pengembalian revisi diperiksa lewat dokumentasi. Uji memakai satu Mac dengan sesi grafis dan izin tangkapan layar. SHA sementara hanya mengidentifikasi hasil lokal pada putaran ini. Skrip menghapus ketiga repo setelah selesai.

Leader juga menjalankan `node scripts/browser-ipv4.mjs` pada sumber yang sama. Chromium lulus 38 skenario, exit 0.
