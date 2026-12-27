# Mengukur satu sesi di macOS

Astra menambahkan [probe Blood](../../../measure.blood), [pengendali percobaan](../../../scripts/measure.mjs), [perhitungan](../../../scripts/measure-metrics.mjs) dan [uji acuan](../../../scripts/measure-metrics.test.mjs). Probe hanya ditautkan sebagai program uji. API pustaka tetap sama.

## Mengulang pengukuran

Gunakan dua commit lokal tepercaya yang menyediakan API statistik 0023. Dari akar paket dengan dependensi dari `sh scripts/prepare-rtc.sh` dan `sh scripts/prepare-rtc.sh --browser`, jalankan secara berurutan.

```sh
blood check
BLOOD_NO_VERDICT_CACHE=1 blood test
node --test scripts/*.test.mjs
node scripts/measure.mjs 65f09ab 2548fd9 > .blood/measure.jsonl
RTC_MEASURE_ABORT=1 node scripts/measure.mjs 65f09ab 2548fd9 > .blood/interrupted.jsonl
```

Perintah terakhir sengaja keluar dengan kode 1. Gunakan nama berkas baru bila ingin menyimpan hasil lama. Jangan masukkan JSONL ke Git. Setiap baris percobaan menyimpan UUID lokal, revisi, pengulangan, konfigurasi, interval, sampel dan hasil. Baris pembanding menyimpan pasangan UUID, kegagalan serta median dan rentang tiap revisi. Percobaan gagal tetap muncul dengan fase dan alasan. Jika satu sisi gagal, pasangan itu tidak menyumbang angka. Bila hanya satu metrik hilang, kedua sisi dikeluarkan dari ringkasan metrik tersebut.

Kedua revisi dibangun terpisah dari arsip Git dengan probe, dependensi native dan media yang sama. Perubahan di 0025 terutama menambah probe lain. Pasangan ini menguji keterulangan. Selisihnya tidak menunjukkan dampak perubahan algoritme. Chrome dan Blood berjalan di macOS 27.3.1 arm64 pada Apple M4 Pro yang sama. Gunakan Node 26.15.1, Chrome for Testing 161.0.8219.4 dan Blood 0.0.23 d1b78d0b dalam mode release.

## Beban dan titik ukur

Untuk uji singkat ini, satu sesi IPv4 loopback mengulang satu gambar sintetis H.264 Baseline 1280 × 720. Setiap pengiriman memakai timestamp RTP baru. Target masukan 25 fps, semua gambar IDR, 3.940.200 bit/detik sebelum pengemasan. MTU 1.200 byte. Opus 64 kbit/detik tiap 20 ms. Chrome memanggil kirim untuk ping biner bernomor 4 byte tiap detik dan Blood menggemakannya.

Pemanasan 1 detik disusul fase stabil, gangguan dan pemulihan masing masing 2 detik. Waktu aktual mengikuti jam monoton. Tiga pengulangan dilakukan untuk tiap profil dan revisi, bergantian dalam urutan yang sama. Durasi, fps dan pola keyframe berbeda dari usulan awal. Uji ini tidak mengukur dua sesi serentak, beban dekode video bergerak atau kestabilan jangka panjang.

| Profil | Aturan relay UDP lokal |
| --- | --- |
| Dasar | Tanpa pembatasan tambahan. |
| Kehilangan | Saat gangguan, buang acak 3% datagram keluar dari Blood dengan seed 26 dan tambah 40 ms per arah. Semua jenis datagram pada soket yang sama ikut terdampak. |
| Kapasitas | Jadwalkan pengiriman keluar berdasarkan panjang datagram pada 20, 4 dan 15 Mbit/detik. Antrean yang tersisa ikut mengalir ke fase berikutnya. |

Angka jaringan adalah pengaturan relay. Ketelitian timer Node dan penjadwalan OS memengaruhi hasil. Tidak ada injeksi jitter atau pertukaran urutan khusus. Setiap perubahan relay diikuti penanda Chrome. Selisih `acknowledged − local` membatasi waktu permintaan penanda termasuk pembacaan statistik. Durasi pemulihan memakai jam Chrome dari penanda sampai ID tampilan baru pertama pada fase pemulihan. Tanpa gambar baru, catat panjang observasi. Ini mengukur tampilan berikutnya, termasuk gambar yang sudah mengantre. Tidak ada pengurangan waktu dari dua jam berbeda.

* **Video.** Hitung timestamp RTP unik pada callback presentasi Chrome dalam interval setengah terbuka, bagi dengan durasi Chrome dalam detik. Simpan jeda antartampilan dalam ms serta delta `framesDecoded`. Tanpa rangkaian penanda sumber lengkap, jangan simpulkan jumlah gambar hilang dari selisih fps.
* **Pengirim.** Gunakan dua sampel statistik Blood terakhir di batas fase, sekitar 200 ms antarbacaan. Bagi delapan kali delta byte dengan durasi antarsampel dalam detik. Laju video sudah mencakup RTX. Tampilkan RTX dan audio terpisah. Bedakan pembuangan slab, keyframe yang masuk antrean dan pengiriman ulang dari perubahan `packetsLost` Chrome serta hitungan injeksi relay.
* **Paket.** Rasio asli dan tersisa di Chrome berstatus `Unavailable`. Uji acuan hanya memasukkan metadata satu run dan sesi per trace terkendali. Waktu kirim asli menentukan interval. Cocokkan SSRC dan nomor diperluas, atau FID dan OSN yang sudah dibuka oleh peer, sampai 5 detik setelah interval. Generasi ambigu, penyebut kosong atau jejak tak lengkap tidak menghasilkan rasio.
* **Pesan.** Pakai jam monoton Chrome dari pemanggilan kirim sampai balasan pertama dengan ID sama. Batas 5 detik per ping dan tambahan tunggu akhir 5 detik. Pisahkan penolakan, penerimaan antrean, balasan tepat waktu, terlambat, duplikat, tanpa jawaban dan observasi terpotong. Urutkan sampel valid dan ambil peringkat satu berbasis `ceil(p × n)`. Sampel kosong tidak punya persentil. Pemanasan disimpan terpisah.
* **Proses.** `ps -p PID -o time=,rss=` mengamati pengirim Blood saja sekitar sekali per detik. CPU adalah 100 kali delta waktu CPU dibagi delta waktu nyata. Satu inti penuh bernilai 100%. Bagi RSS dalam KiB dengan 1.024 untuk MiB. Catat awal, puncak sampel dan akhir serta bacaan setelah sesi dilepas sebelum proses keluar.
* **Privasi.** SDP dan media melewati pipa privat. Pengukuran tetap lokal tanpa isi pesan, alamat antarmuka, kunci atau telemetri eksternal. Tidak ada target kinerja produk.

## Verifikasi macOS

Developer Sol memeriksa implementasi Astra secara terpisah. Hasil akhir `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (139/139) dan `node --test scripts/*.test.mjs` (15/15) keluar 0. Kasus acuan menghasilkan 28 fps, 4 Mbit/detik termasuk RTX, sembilan RTT dan satu tanpa jawaban, pemulihan 250 ms serta CPU 120%. Jejak terkendali menghasilkan kehilangan asli 3% dan tersisa 1%. Tanpa pasangan, angka tidak tersedia. Pergantian jenis bukti dan seed ditolak. Tidak ada alamat, SDP, kunci atau isi media dalam JSONL yang diperiksa.

Perintah pengukuran keluar 0 dengan 18 sesi dan sembilan pasangan. Uji interupsi terpisah keluar 1, mencatat `disturbance/interrupted` dengan konfigurasi dan sampel parsial. [Perbaikan jeda](bugs/BUG-001.md) diperiksa memakai seluruh waktu tampilan mentah sebelum menerima hasil. Kolom pemulihan pada profil dasar hanya mengukur waktu sampai tampilan berikutnya.

| Profil | Commit | Ulangan | fps stabil / gangguan / pulih | RTT p95 (ms) | Pemulihan (ms) | CPU (%) | RSS puncak / tutup (MiB) | Injeksi / datagram saat gangguan |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| base | `65f09ab` | 1 | 24.3 / 24.2 / 24.3 | 1.4 | 38.1 | 5.4 | 11.55 / 11.59 | 0 / 1094 |
| base | `2548fd9` | 1 | 24.2 / 24.2 / 23.8 | 2.3 | 65.4 | 5.8 | 11.67 / 11.73 | 0 / 1093 |
| base | `65f09ab` | 2 | 24.3 / 24.3 / 23.8 | 1.8 | 55.1 | 5.1 | 11.66 / 11.72 | 0 / 1092 |
| base | `2548fd9` | 2 | 24.3 / 23.8 / 24.2 | 1.6 | 24.6 | 5.6 | 11.70 / 11.77 | 0 / 1093 |
| base | `65f09ab` | 3 | 24.3 / 23.8 / 24.3 | 1.0 | 44.3 | 5.6 | 11.53 / 11.59 | 0 / 1093 |
| base | `2548fd9` | 3 | 24.3 / 24.3 / 24.3 | 2.9 | 21.1 | 5.6 | 11.77 / 11.83 | 0 / 1093 |
| loss | `65f09ab` | 1 | 24.3 / 15.9 / 24.8 | 84.0 | 26.1 | 5.5 | 11.61 / 11.66 | 35 / 1100 |
| loss | `2548fd9` | 1 | 24.3 / 11.4 / 19.3 | 82.0 | 77.6 | 5.6 | 12.25 / 12.30 | 31 / 811 |
| loss | `65f09ab` | 2 | 24.3 / 11.9 / 19.4 | 82.6 | 19.4 | 5.0 | 12.38 / 12.42 | 31 / 823 |
| loss | `2548fd9` | 2 | 24.3 / 11.9 / 17.9 | 82.4 | 127.0 | 5.0 | 12.73 / 12.77 | 30 / 802 |
| loss | `65f09ab` | 3 | 24.3 / 10.9 / 18.3 | 83.6 | 56.1 | 5.6 | 12.73 / 12.94 | 29 / 751 |
| loss | `2548fd9` | 3 | 24.3 / 10.9 / 18.8 | 80.8 | 63.2 | 5.5 | 12.16 / 12.20 | 29 / 730 |
| capacity | `65f09ab` | 1 | 24.3 / 23.3 / 24.3 | 47.5 | 47.1 | 5.6 | 11.77 / 11.83 | 0 / 1074 |
| capacity | `2548fd9` | 1 | 23.7 / 23.8 / 24.3 | 56.4 | 5.5 | 5.4 | 11.72 / 11.75 | 0 / 1082 |
| capacity | `65f09ab` | 2 | 23.8 / 24.3 / 23.8 | 46.0 | 54.6 | 5.3 | 11.62 / 11.67 | 0 / 1094 |
| capacity | `2548fd9` | 2 | 23.8 / 23.8 / 23.8 | 61.1 | 39.3 | 5.5 | 11.77 / 11.80 | 0 / 1083 |
| capacity | `65f09ab` | 3 | 23.8 / 23.8 / 23.8 | 28.8 | 28.8 | 5.3 | 11.61 / 11.67 | 0 / 1093 |
| capacity | `2548fd9` | 3 | 23.9 / 23.8 / 24.3 | 42.7 | 16.3 | 6.0 | 11.73 / 11.80 | 0 / 1076 |

Ping dalam tiga fase utama, seluruh percobaan

* accepted 118
* answered 118
* late 0
* duplicates 0
* rejected 0
* unanswered 0
* incomplete 0
