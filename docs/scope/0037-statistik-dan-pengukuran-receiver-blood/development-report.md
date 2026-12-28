# Verifikasi 0037 di macOS arm64

Basis main `7ac40ea` dengan perubahan lokal. Mac16,11, macOS 27.3.1 dan Blood 0.0.23. Leader Astra menulis spesifikasi setelah pemeriksaan subagen Astra. Subagen gpt-6.2-sol high mengerjakan implementasi dan tes sebagai satu tugas terkoordinasi. Metadata Codex mengonfirmasi model dan tingkat penalaran. Sesuai permintaan, commit menunggu tes akhir dan pembaruan graf.

## Bukti sesi

Jalankan [alat ukur](../../../tests/e2e/measure/README.md) dengan metode `sck-metal-window-v1`, seed 1, beban `desktop-120x80-loopback-<kasus>`. Setiap baris berasal dari sesi terpisah. Waktu dalam ms dihitung dari ns monoton. Kolom gambar mencatat tangkapan, pengajuan, penerimaan, gambar lengkap, pengambilan, dekode dan sinkronisasi GPU secara berurutan.

| Kasus | Exit | Gambar | Diganti | RTT | Jendela |
|---|---:|---|---:|---:|---:|
| normal | 0 | 9 / 9 / 4 / 4 / 4 / 4 / 4 | 0 | 1,149 | 72,945 |
| normal ulang | 0 | 9 / 9 / 4 / 4 / 4 / 4 / 4 | 0 | 0,757 | 90,088 |
| hold | 0 | 9 / 9 / 7 / 7 / 4 / 4 / 4 | 3 | 0,969 | 740,656 |
| late-picture | 0 | 10 / 10 / 7 / 7 / 7 / 7 / 7 | 0 | 0,546 | 482,390 |

AC-1 dan AC-2. Pada sesi pertama tangkapan keempat cocok dengan RTP 117000. Hasil dekode tersedia setelah 29,892 ms dan sinkronisasi GPU selesai dalam 34,588 ms sejak callback tangkapan. Lima pengajuan tanpa pasangan terjadi setelah Viewer tutup. Tes RTC memeriksa duplikat, putaran, penggantian, kedaluwarsa dan reset saat tutup.

AC-3. Uji awal pengamat gagal mengenali warna hasil komposisi. Toleransi kanal merah khusus pengamat tetap terpisah dari pemeriksaan Metal. Uji ulang mendeteksi pola awal dan perubahan pilihan. Kasus wrong-picture menghasilkan RTT 1,113 ms tanpa waktu visual. Kasus wrong-ack tidak memberi RTT sah. Kasus stop-error tetap menyimpan kedua durasi dan menandai kegagalan Host. Kasus close dan deny mencatat kegagalan sesi. Kelimanya menghasilkan JSON dengan alasan dan exit 1 sesuai harapan.

AC-4. Dua sesi normal dapat dibandingkan. Normal dan hold ditolak. Di tests/e2e/measure, `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus dengan 4 tes termasuk putaran, pasangan ambigu, sampel hilang dan metadata kosong atau berbeda. Tidak ada gambar, isi pilihan atau SDP pada laporan.

AC-5. `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus 208 tes workspace. Perintah regresi mengikuti [daftar 0036](../0036-pemulihan-paket-nack-dan-rtx/test-report.md). Input, Viewer, desktop dan receiver lulus. Pada putaran pertama `scripts/session-test.sh` gagal 1 dari 22 pada kasus 403 saat nominasi dengan DisconnectReason tag 2. Pengulangan tanpa edit lulus 22/22. Penyebab belum terisolasi. Video lulus 28/28 dan Main 10 lulus 29/29. Paket lulus 200 tes dan konsumen eksternal. Chromium IPv4 lulus 2 kasus Host dan 38 kasus lengkap. Transport C lulus kompilasi ketat dan 5 kelompok tes.

## Verifikasi setelah ulasan pertama

Pengembang Sol menyimpan penghitung selama sesi aktif serta memeriksa ulang bukti mentah saat membandingkan laporan. Uji ulang `blood check`, 209 tes workspace dan 8 tes alat ukur lulus tanpa cache. Dua sesi normal, hold dan late-picture lulus. Enam kasus gagal yang diharapkan memberi exit 1 termasuk disconnect setelah frame pertama. Ini penutupan lokal terkontrol. Host mencatat 1 gambar dan 3 paket, Viewer menerima, melengkapi dan mengambil 1 gambar. Empat kasus CLI merge dengan satu berkas kosong atau hilang mempertahankan sesi, metadata dan sisi lain. CLI compare menolak 13 perubahan pada metode, beban, seed, status, durasi, waktu pengamatan atau jumlah penggantian. Tes desktop dan Viewer lulus, demikian pula pengulangan 22 tes sesi.

## Verifikasi setelah ulasan kedua

Dua tes tambahan gagal sebelum perbaikan dan lulus sesudahnya. RTP awal nol mendapat satu pasangan. Kiriman setelah Host tutup dan peristiwa Viewer setelah Viewer tutup ditolak. Ekor Host tetap sah. Pemeriksaan dan pengujian tanpa cache lulus 209 tes workspace dan 10 tes alat ukur. Sesi normal, hold dan late-picture serta pengujian masukan tidak sah diulang dan lulus.

## Verifikasi setelah ulasan ketiga

Dua kasus tambahan penghitung lintas proses mereproduksi BUG-004 sebelum perbaikan. Setelah perbaikan, 209 tes workspace dan 12 tes alat ukur lulus tanpa cache. Pengulangan normal, hold dan late-picture, perbandingan dua sesi normal, empat masukan parsial dan penolakan 13 perbandingan tidak sah lulus.
