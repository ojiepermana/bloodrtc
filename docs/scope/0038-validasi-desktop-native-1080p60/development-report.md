# Verifikasi pengembangan 0038 pada macOS

Astra memimpin di main dari `4102e0249082929487d2d0f730ea828de85778cd`. Subagen Architect Astra memeriksa batas SDP, input, jendela dan pengamatan. Subagen Developer Sol menangani aplikasi. Leader menulis spesifikasi, pilihan profil Receiver, alat ukur dan tes. Satu commit ditunda sampai seluruh gate dan Graphify lulus sesuai instruksi pengguna.

## Bukti awal

Mesin Mac16,11 dengan Apple M4 Pro, tampilan 3420 × 2138 pada skala 2× dan 60 Hz. Ini hasil selama pengembangan, bukan tes akhir.

| Perintah | Hasil |
|---|---|
| blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test | 210/210 sebelum integrasi. Saat integrasi, 209/210 pada uji ACK 0030 (RtcError tag 1). Uji tunggal native lulus 1/1 dan pengulangan lengkap lulus 210/210. Penyebab belum pasti. |
| tests/e2e/bench, blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test | 3/3, data acuan 1080 pembaruan dan kasus gagal |
| scripts/session-test.sh dan scripts/video-test.sh, juga dengan --main10 | 22/22, 28/28 dan 29/29 |
| scripts/package-test.sh dan scripts/receiver-test.sh | 201/201, konsumen luar dan dua proses IPv4 lulus |
| packages/rtc/scripts/transport_test.c | 5 kelompok lulus |
| node scripts/browser-ipv4.mjs --host --release | 2/2, cad2414b-b0c9-448d-b522-de6db337e66f |
| node scripts/browser-ipv4.mjs | 38/38, 42d4cde7-fc0c-4313-bbcf-0ecbb64550b3. Regresi ini mencakup LAN dan terpisah dari pengukuran lokal. |
| tests/e2e/input-macos.sh, viewer-macos.sh dan desktop-macos.sh | Ketiganya exit 0, termasuk pemakaian ulang port |
| tests/e2e/measure | 12/12. measure-macos.sh sempat gagal build saat deklarasi Bench masih ditulis. Setelah integrasi, sesi normal exit 0. |

## Percobaan sumber terpisah

Probe sementara pada adapter Host dengan satu jendela memperlihatkan SPS 42002a untuk Baseline 4.2 dan penolakan di awal. Constrained Baseline otomatis menghasilkan 42c02a. Dengan 1080 pembaruan, tangkapan dan encode saja memperoleh 835/840 di bagian stabil. Dua percobaan tambahan dengan interval tangkapan nol lalu prioritas interaktif memberi 837/840 dan 837/840. Belum ada penerima dalam probe ini.

Acuan 0026 menggunakan Chrome, video 720p25, audio serta relay. Data aiortc yang setara tidak tersedia. Tidak ada klaim perbandingan angka.

Build bersih tests/e2e/desktop-clean-macos.sh dengan CMake 4.5.1 dari mise lulus, termasuk 210 tes dan desktop 0033. Percobaan pertama tanpa jalur CMake berhenti sebelum build.

Subagen Developer pertama menulis kedua aplikasi. Sesi 100 berhenti setelah tiga pembaruan tanpa frame dan subagen menambahkan diagnostik sebelum dihentikan. Dalam salinan uji, Leader memakai Constrained Baseline otomatis dan minimum 24 Mbps khusus mode bench. Sesi 2070422699 mencapai 833/840 di tangkapan, GPU dan jendela. Viewer menunggu sampai deadline karena jumlah gambar tidak mencapai ambang pengurasan. Pengurasan berdasarkan nomor penanda dan interval tangkap nol pada sesi 2323533414 menghasilkan 818/840, 18 respons visual dan kedua exit 0. Integrasi mempertahankan interval minimum 1/120 detik.

## Verifikasi terintegrasi

Sesi 3167389580 oleh subagen verifikasi Sol gagal 831/840. [BUG-001](bugs/BUG-001.md) mencatat percobaan Metal dan kegagalan waktu. Setelah perbaikan, `tests/e2e/bench-macos.sh` exit 0 pada empat sesi berurutan. [Hasil per sesi](development.jsonl) memakai metode sck-h264-metal-60-v1 dengan seed 1. Waktu sumber adalah awal pengajuan gambar ke Metal. Batas selesai GPU adalah waktu callback. Semua ukuran piksel 1920 × 1080 diperiksa di aplikasi. Skrip memeriksa pustaka sistem, proses, berkas signaling dan pemakaian ulang kedua port.

| Sesi | Pemanasan sumber / tangkapan / GPU / jendela | Stabil | Ekor | Rentang stabil tujuan (detik) | Input | Exit Host / Viewer |
|---|---|---|---|---|---|---|
| 2523184706 | 180 / 168 / 168 / 168 | 840 | 60 | 13,982235 | 18 | 0 / 0 |
| 1444136698 | 180 / 166 / 166 / 166 | 840 | 60 | 13,984114 | 18 | 0 / 0 |
| 1974862516 | 180 / 167 / 167 / 166 | 840 | 60 | 13,983957 | 18 | 0 / 0 |
| 4250539362 | 180 / 176 / 176 / tanpa pengamat | 840 | 60 | 13,983553 (GPU) | 18 | 0 / 0 |

Pengamatan ini mencakup AC-1 sampai AC-4 dan pemeriksaan proses AC-5. Sesi kontrol menilai respons visual di GPU. Tidak ada bukti waktu panel fisik. Angka mencakup kehilangan saat pemanasan.

## BUG-002. Validasi input

Peninjau Terra meminta tes langsung untuk penolakan pesan. Leader menambahkan kasus pendek, panjang, versi dan jenis salah, pilihan tidak cocok, ID lama dan mendatang, duplikat, batas dan balasan tanpa permintaan. Tes Viewer memastikan waktu lama tetap utuh. Hanya tes yang berubah setelah rangkaian empat sesi. Filter singkat `blood test 0038` tidak dikenali. Gunakan seluruh suite.

Subagen verifikasi Sol mengonfirmasi kedua tes native terdaftar. blood check dan BLOOD_NO_VERDICT_CACHE=1 blood test lulus 212/212 tanpa cache.

## Verifikasi setelah perbaikan penjadwalan

Subagen debug Sol menjalankan blood check serta BLOOD_NO_VERDICT_CACHE=1 blood test, 212/212. Leader mengulang `tests/e2e/bench-macos.sh` dengan exit 0. Empat baris terakhir [hasil pengembangan](development.jsonl) mencatat versi dengan presentasi terjadwal. Setiap sesi menghasilkan 1080 pembaruan sumber, 840 nomor stabil pada semua tahap aktif, 60 nomor ekor, 18 balasan dan perubahan teramati, kedua exit 0 serta pengikatan ulang port. Jumlah unik tujuan saat pemanasan masing masing 167, 168, 175 dan 171. Rentang stabil tujuan 13,984556, 13,988316, 13,983328 dan 13,985348 detik.
