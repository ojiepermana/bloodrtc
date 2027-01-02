# Pengujian akhir 0025 di macOS

**PASS untuk M1, M2 dan M3** pada 27 Desember 2026 UTC. Tester menjalankan ulang rencana [spesifikasi](../../specs/0025-interoperabilitas-browser-desktop.md) sebagai subagent setelah [review](review-report.md) atas `f31d6c0`. Di `rtc` cabang `main`, revisi uji `6adc57e` hanya menambahkan laporan review sejak revisi yang diperiksa. Desain yang sudah disetujui dipakai kembali.

Pengirim dan penerima berjalan di Mac yang sama dengan macOS 27.3.1 arm64, Blood 0.0.23 d1b78d0b dan Node 26.15.1. Pengujian ini memakai empat sesi per browser. Seluruh 12 sesi mencapai `playback: Pass`. Tidak ada kegagalan, pemblokiran izin, penghentian manual atau pengulangan. L1, L2, L3, W1, W2 dan W3 ditunda atas arahan pengguna dan tetap `NotRun`. Penerimaan lintas sistem masih terbuka.

## Pelaksanaan

Perintah berjalan satu per satu dari akar paket dengan prasyarat [laporan pengembangan](development-report.md). Firefox menggunakan `FIREFOX_APP` dan `STREAMLY_FIREFOX_PROFILE` untuk aplikasi dan profil sementara khusus uji. Playwright menekan **Start RTC test** di Chrome. Tester menekan tombol yang sama melalui antarmuka Firefox dan Safari.

| Perintah | Target | Hasil | Kode keluar |
| --- | --- | --- | --- |
| `blood check` | Validasi paket | `ok: check` | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | Regresi | 139 lulus, 0 gagal, 0 dilewati, 0 ditolak | 0 |
| `blood build --release streamlyrtc.desktop.main -o .blood/desktop` | Probe pengirim | Biner berhasil dibuat | 0 |
| `node --test scripts/desktop-evidence.test.mjs` | Validasi bukti dan regresi | 6 lulus, 0 gagal, 0 dilewati | 0 |
| `node scripts/desktop-browser.mjs M1` | Chrome for Testing 161.0.8219.4, IPv4 loopback | 4 sesi lulus | 0 |
| `node scripts/desktop-browser.mjs M2` | Firefox 162.0.2, IPv4 LAN pada Mac yang sama | 4 sesi lulus | 0 |
| `node scripts/desktop-browser.mjs M3` | Safari 27.3.1, IPv4 loopback | 4 sesi lulus | 0 |

Blood memperingatkan bahwa penyimpanan bawaan memakai cache pengguna. Batas waktu per browser 120 detik, per probe 60 detik, per pemeriksaan media atau kanal 8 detik dan per sisi saat tutup 5 detik. Semua pemeriksaan selesai dalam batas tersebut.

## AC-1 dan AC-3, tawaran dan pilihan

Setiap sesi mengharapkan dekode profil yang ditawarkan atau bukti pemutaran cadangan bila profil absen. Sesi keempat membatasi tawaran ke H.264 sambil meminta Main10. Pada ketiga browser, sesi itu menghasilkan `NotOffered` untuk Main10 dan memutar H.264 tanpa RTX.

| Sel | H.264 pada jawaban | Tawaran HEVC asli | Sumber yang berhasil diputar saat meminta Main dan Main10 | Opus PT | Stereo tawaran/jawaban | Batas pesan tawaran/jawaban (byte) |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | 64001f | Main PT 49, Main10 PT 51 | Main 8 bit dan Main10 10 bit, keduanya `Pass` | 111 | tidak/ya | 262144/262144 |
| M2 | 42e01f | Tanpa HEVC | Keduanya `NotOffered`, cadangan H.264 | 109 | ya/ya | 1073741823/262144 |
| M3 | 640c1f | H.265 PT 35 tanpa profile-id | Keduanya `NotOffered` untuk profil eksplisit, sumber Main 8 bit pada kedua sesi | 111 | tidak/ya | 262144/262144 |

Semua sumber H.264 memakai Baseline. Safari hanya membuktikan dekode sumber Main 8 bit. Browser menawarkan video `recvonly` dan pengirim menjawab `sendonly`. TWCC, transport-cc dan playout-delay muncul di kedua deskripsi. Bukti ini terbatas pada negosiasi ekstensi. Nada mono menguji keluaran audio dan belum menguji pemisahan stereo.

## AC-2, AC-4 dan AC-5, bukti sesi

Tiap baris memuat PT video dan RTX bila tersedia. Dekode menunjukkan perubahan `framesDecoded` pada laporan dan SSRC yang sama dalam tiap tahap. Paket adalah jumlah kumulatif video/audio dari pengirim. Tutup mencatat waktu pengikatan ulang port pengirim dan waktu penutupan browser dalam milidetik. ID sesi cukup untuk menghubungkan pengamatan dengan percobaan tanpa mencatat SDP mentah atau data desktop.

| Sel | Permintaan | Run ID | PT | Dekode | Paket | Tutup |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | H.264 | 30e4e35f-f80a-4d6e-ad8f-4f7463927dbe | 118/119 | 4→5, 7→8, 10→11 | 20/23, 32/23, 44/39 | 5/33 |
| M1 | Main | 9cc2a19b-6f4c-4645-81ee-a3cdabdd1b1a | 49/50 | 4→5, 10→11, 16→17 | 24/28, 48/28, 72/58 | 4/33 |
| M1 | Main10 | f8e449e1-9a4a-4e33-9935-4fc8b706c929 | 51/52 | 4→5, 10→11, 16→17 | 24/28, 48/28, 72/58 | 3/33 |
| M1 | Main10 terbatas | a4adcb74-d11d-4818-b855-0c9405b12ef5 | 118 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/38 | 4/33 |
| M2 | H.264 | d45cbf1c-0491-43fb-b286-125742d5f83b | 126/127 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/36 | 2/30 |
| M2 | Main | 5096d852-a04a-4dc2-a271-3d1a8b1798bf | 126/127 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/36 | 2/31 |
| M2 | Main10 | 63349b7b-dead-43a3-8cbd-495ccb39837e | 126/127 | 4→5, 2→3, 5→6 | 20/22, 32/22, 44/35 | 2/31 |
| M2 | Main10 terbatas | 2d6e407b-f6a6-4ad0-b6a2-a8a6c1b00ec0 | 126 | 4→5, 2→3, 5→6 | 20/23, 32/23, 44/36 | 3/31 |
| M3 | H.264 | 3c88dd92-27dc-47a3-a173-791eec4fc6ae | 96/97 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/37 | 5/33 |
| M3 | Main | edccdae6-06c0-481d-b974-3cd545ba74be | 35/36 | 4→5, 10→11, 16→17 | 28/32, 52/32, 76/63 | 4/33 |
| M3 | Main10 | fcf6525e-c3a2-4d71-ac3a-d7df31d303e5 | 35/36 | 4→5, 10→11, 16→17 | 28/32, 52/32, 76/61 | 4/32 |
| M3 | Main10 terbatas | 3dae070b-d724-48e3-9e27-64f43aba0bbe | 96 | 4→5, 7→8, 10→11 | 20/22, 32/22, 44/40 | 4/33 |

Pada tiap koneksi, Opus berubah dari `recvonly` dengan jawaban `sendonly` ke `inactive`, lalu kembali dengan penerima audio baru. Pada ketiga tahap, setiap sesi menampilkan gambar bernomor 1 dan 2, 3 dan 4, lalu 5 dan 6. Web Audio mengukur 1008 Hz, hening, lalu 1008 Hz untuk acuan 1 kHz. Tiap tahap mengembalikan empat balasan yang cocok untuk ping dengan ID dan tahap baru, biner `00 ff 00`, teks kosong dan biner kosong. Kanal data dan koneksi browser mencapai `closed`. Pengirim mengonfirmasi penutupan dan port UDP berhasil diikat ulang sebelum probe keluar.

Uji negatif Node menolak catatan yang hanya menyatakan terhubung, versi hilang, media atau balasan kurang, penutupan sepihak, serta profil dan sumber yang keliru. Pencatat membedakan penolakan pemutaran dari kegagalan dekode, mencatat akhir pipa sekali dan memberikan identitas baru untuk kegagalan sebelum tawaran berikutnya.
