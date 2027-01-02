# Uji akhir pengukuran sesi di macOS

Tester Sol menjalankan [prosedur pengukuran](development-report.md) pada `73c68a2`, dengan kode yang diulas pada `977db0f`. Lingkungan sama dengan pengukuran ulang Developer. Setiap sesi menggunakan Chrome for Testing 161.0.8219.4, Blood 0.0.23, macOS 27.3.1 arm64 dan jalur IPv4 loopback. Linux dan Windows ditunda.

| Perintah | Kode keluar | Hasil |
| --- | --- | --- |
| `blood check` | 0 | Paket valid |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | 139 lulus, tidak ada yang dilewati |
| `node --test scripts/*.test.mjs` | 0 | 18 lulus termasuk 11 tes pengukuran |
| `node scripts/measure.mjs 65f09ab 2548fd9` | 0 | 18 sesi lengkap, 9 pasangan dan 3 ringkasan |
| `STREAMLY_MEASURE_ABORT=1 node scripts/measure.mjs 65f09ab 2548fd9` | 1 sesuai harapan | `disturbance/interrupted`, 16 sampel pengirim dan 4 sampel proses tanpa hasil pengganti |

## Bukti penerimaan

* **AC-1 dan AC-4.** Setiap pasangan memiliki lingkungan, beban, alat, seed dan profil yang sama. Uji negatif menolak pergantian jenis bukti, versi penyedia berbeda, metadata hilang dan ketidaksesuaian fase. Pembacaan ulang JSONL mencocokkan median dan rentang dari tiga pengulangan tiap revisi.
* **AC-2.** Chrome mendekode 2.449 gambar pada tiga fase utama. Penghitungan terpisah dari waktu tampilan mengonfirmasi 2.434 jeda dan persentil. Seluruh 110 ping utama terjawab. Relay membuang 189 dari 5.229 datagram saat gangguan profil kehilangan. Rasio kehilangan asli dan tersisa berstatus `Unavailable` pada browser. Uji angka acuan mencakup pemulihan 250 ms serta kehilangan asli 3% dan tersisa 1% pada peer terkendali buatan.
* **AC-3.** Hasil hitung ulang dari delta CPU dan waktu nyata, RSS dan sampel setelah tutup cocok dengan laporan pengirim. Browser dan relay tidak termasuk dalam CPU dan RSS tersebut.
* **AC-5.** Pemeriksaan rekaman lengkap dan terputus tidak menemukan SDP, kunci, alamat IP atau muatan. Angka hanya menggambarkan pengujian ini.

## Hasil per sesi

| Profil | Commit | Ulangan | fps stabil / gangguan / pulih | RTT p95 (ms) | Pemulihan (ms) | CPU (%) | RSS puncak / tutup (MiB) | Injeksi / datagram saat gangguan |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| base | `65f09ab` | 1 | 23.8 / 24.2 / 24.2 | 2.3 | 21.2 | 5.4 | 11.56 / 11.62 | 0 / 1094 |
| base | `2548fd9` | 1 | 24.3 / 23.8 / 24.3 | 3.7 | 8.5 | 6.0 | 11.70 / 11.77 | 0 / 1072 |
| base | `65f09ab` | 2 | 24.3 / 23.7 / 24.3 | 3.3 | 17.0 | 5.8 | 11.58 / 11.62 | 0 / 1093 |
| base | `2548fd9` | 2 | 23.8 / 24.3 / 23.8 | 2.4 | 4.2 | 5.8 | 11.69 / 11.73 | 0 / 1093 |
| base | `65f09ab` | 3 | 24.8 / 23.8 / 23.8 | 1.6 | 55.4 | 5.6 | 11.61 / 11.66 | 0 / 1092 |
| base | `2548fd9` | 3 | 24.3 / 23.8 / 24.8 | 2.7 | 2.7 | 5.8 | 11.72 / 11.78 | 0 / 1093 |
| loss | `65f09ab` | 1 | 24.3 / 14.4 / 24.8 | 84.2 | 23.2 | 5.5 | 11.62 / 11.69 | 36 / 1121 |
| loss | `2548fd9` | 1 | 23.8 / 12.9 / 20.8 | 82.5 | 15.6 | 5.4 | 12.66 / 12.72 | 31 / 836 |
| loss | `65f09ab` | 2 | 24.3 / 11.9 / 18.4 | 81.3 | 54.8 | 5.1 | 12.86 / 12.97 | 30 / 792 |
| loss | `2548fd9` | 2 | 24.3 / 11.4 / 18.8 | 83.6 | 6.8 | 5.9 | 12.19 / 12.23 | 30 / 782 |
| loss | `65f09ab` | 3 | 24.3 / 13.9 / 22.3 | 81.4 | 44.2 | 6.1 | 12.86 / 12.89 | 32 / 915 |
| loss | `2548fd9` | 3 | 24.3 / 12.4 / 20.8 | 80.2 | 1.1 | 5.8 | 12.34 / 12.41 | 30 / 783 |
| capacity | `65f09ab` | 1 | 24.3 / 23.9 / 23.7 | 42.0 | 59.7 | 5.0 | 11.53 / 11.59 | 0 / 1094 |
| capacity | `2548fd9` | 1 | 24.3 / 23.3 / 24.7 | 31.5 | 0.0 | 5.6 | 11.66 / 11.72 | 0 / 1094 |
| capacity | `65f09ab` | 2 | 24.3 / 23.3 / 24.7 | 29.7 | 2.9 | 5.4 | 11.61 / 11.67 | 0 / 1093 |
| capacity | `2548fd9` | 2 | 24.3 / 23.3 / 24.7 | 32.9 | 8.1 | 5.6 | 11.59 / 11.62 | 0 / 1093 |
| capacity | `65f09ab` | 3 | 24.3 / 23.8 / 24.3 | 33.8 | 25.1 | 5.3 | 11.64 / 11.69 | 0 / 1092 |
| capacity | `2548fd9` | 3 | 23.8 / 23.7 / 24.3 | 46.7 | 0.7 | 5.0 | 11.70 / 11.73 | 0 / 1074 |

Ping dalam tiga fase utama, seluruh percobaan

* accepted 110
* answered 110
* late 0
* duplicates 0
* rejected 0
* unanswered 0
* incomplete 0
