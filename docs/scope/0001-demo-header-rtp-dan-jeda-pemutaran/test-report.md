# 0001 · Hasil pengujian

**Lulus.** Ketiga tes bawaan berjalan tanpa cache di kedua mesin Blood. Tidak ada tes gagal, dilewati, atau ditolak. Kedua eksekusi menguji tiga kasus yang sama.

Subagent `tester01` menguji `035ec5ab3426a2e7fa472b20126e1668c60e7383` pada macOS 27.3.1 arm64 dengan Blood 0.0.23 (`#d1b78d0b`) dan Python 3.9.6. Metadata Codex mengonfirmasi `gpt-6.2-sol` dengan upaya `medium`.

| Perintah | Hasil | Kode keluar |
| --- | --- | --- |
| `blood check` | Pemeriksaan tipe dan kepemilikan lulus | 0 |
| `blood lint` | 0 temuan | 0 |
| `blood test --list` | 3 tes terdaftar di [rtp_rtcp.blood](../../../rtp_rtcp.blood#L30) | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine vm` | 3 dijalankan, 3 lulus | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 3 dijalankan, 3 lulus | 0 |
| `blood run` | Satu baris identik dengan [keluaran acuan](development-report.md), diakhiri LF, stderr kosong | 0 |
| [Skrip pemeriksaan sementara](development-report.md#cara-mengulang) | 65.536 dari 65.536 pasangan ID dan 25 dari 25 pasangan batas cocok | 0 |

Untuk 12 masukan RTT sesuai urutan skrip, hasil aktual cocok dengan nilai yang diharapkan, yaitu `4104, 4104, 4104, 0, 0, 2, 2, 2, 4104, 4104, 10, 10`. Angka 4104 berarti kedua batas sebelumnya tetap tersimpan.

Skrip dijalankan terpisah dari tiga tes bawaan. Tidak ada kasus permanen yang ditambahkan. Pengujian berhenti pada fungsi lokal dan keluaran demo.
