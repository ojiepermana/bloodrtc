# 0001 · Demo header RTP dan jeda pemutaran

**Lulus pada 26 Desember 2026.** Dengan ID ekstensi 5 dan 0, demo menghasilkan header **20 byte**. Pada RTT 20 ms, jeda maksimum **100 ms**. Keluaran versi pengembangan dan rilis identik.

Ketiga tes bawaan lulus tanpa cache pada mesin virtual Blood dan versi native rilis. Pemeriksaan terpisah mencakup seluruh 65.536 pasangan ID ekstensi, 25 pasangan batas jeda dan 12 nilai RTT. Semua hasil sesuai dengan acuan. Peninjau independen mengulang pemeriksaan tanpa menemukan masalah.

## Bukti dan cara mengulang

Dari akar repositori, jalankan `blood check`, `blood lint`, `BLOOD_NO_VERDICT_CACHE=1 blood test` dan `blood run`. [Skrip pemeriksaan tambahan](development-report.md#cara-mengulang) membuat salinan sementara dan membandingkan hasil fungsi dengan nilai yang diharapkan.

| Commit lokal pada `main` | Tugas | Bukti |
| --- | --- | --- |
| `14f8c74` | design | [Kondisi awal](resume-report.md) dan [kriteria dari acuan C](architecture-report.md) |
| `c86f8de` | demo | [Keluaran program dan pemeriksaan fungsi](development-report.md) |
| `035ec5a` | demo | [Ulasan independen](review-report.md) |
| `68c2a5e` | demo | [Perintah, lingkungan dan hasil pengujian](test-report.md) |

## Batas kesimpulan

Kode Blood dan salinan TailRTC tetap identik dengan `05890a0d2384ecb63836550f6908a56435d891b9`. Pemeriksaan dilakukan pada macOS arm64 dengan Blood 0.0.23. Demo tidak membuka koneksi, mengirim paket, atau memutar media di browser. Hasil ini tidak membuktikan kemampuan tersebut.

Scope 0001 tetap berstatus `existing`. Keempat kotak berlaku jika ada pengembangan lanjutan. Seluruh commit hanya menambahkan laporan ke repositori lokal. Tidak ada push atau PR. Jika bukti ini perlu ditarik, cukup batalkan commit laporan dari yang terbaru. Tidak ada perubahan aplikasi atau data yang harus dipulihkan.
