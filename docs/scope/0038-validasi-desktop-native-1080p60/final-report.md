# 0038. Desktop 1080p60 pada satu Mac

**AC-1 sampai AC-5 lulus.** Tiga sesi IPv4 loopback menampilkan masing masing 840 penanda unik berurutan pada rentang stabil. Semua 54 pilihan mendapat balasan dan terlihat kembali di Viewer. Kontrol tanpa pengamat Viewer menyelesaikan 840 frame di GPU dan 18 perubahan. Kedua proses keluar normal dan kedua port bisa dipakai kembali pada tiap sesi.

| Sesi | Pemanasan tujuan / 180 | Stabil / 840 | Ekor / 60 | Rentang stabil tujuan | RTT median / P95 | Respons visual median / P95 |
|---|---|---|---|---|---|---|
| 3544422516 | 175 | 840 | 60 | 13,983317 s | 0,400 / 8,359 ms | 150,353 / 156,639 ms |
| 2815410956 | 167 | 840 | 60 | 13,983247 s | 0,313 / 6,404 ms | 147,527 / 150,520 ms |
| 1083624208 | 167 | 840 | 60 | 13,983131 s | 0,278 / 3,090 ms | 143,687 / 194,397 ms |
| 578349348 (GPU) | 169 | 840 | 60 | 13,998901 s | 0,260 / 6,532 ms | 131,267 / 148,614 ms |

[Hasil lengkap](test-report.md#tes-akhir-setelah-perbaikan-waktu-bug-001) memuat durasi Metal, latensi video, bitrate, CPU dan GPU sistem. [Petunjuk pengukuran](../../../tests/e2e/bench/README.md) menjelaskan batas waktu 839 interval, unit dan cara mengulang. Tangkapan kontrol hanya 0,356 ms di bawah batas. Pemanasan kehilangan beberapa nomor di setiap sesi. Bukti ini tidak menjamin kelancaran pada beban lain dan tidak mengukur waktu panel fisik. Tidak ada perbandingan dengan LAN atau aiortc.

## Riwayat dan cakupan

Astra memimpin di main dari `4102e0249082929487d2d0f730ea828de85778cd`. Subagen Astra memeriksa desain. Astra dan Sol mengerjakan implementasi. Sol menguji dan menangani [BUG-001](bugs/BUG-001.md). Dua putaran tes gagal sebelum perbaikan penjadwalan Metal. [Pengembangan](development-report.md) mencatat semua perubahan dan tes ACK 0030 yang sempat gagal. Kegagalan penghitung 0037 juga tidak terulang. Penyebab keduanya belum pasti.

[Tiga ulasan independen](review-report.md) oleh subagen gpt-6.1-terra high menutup BUG-002 dengan tes langsung kedua validator dan menyetujui seluruh 31 berkas setelah perbaikan. Penguji gpt-6.2-sol medium memeriksa revisi workflow `dfd90f18126b6ee124827f3f071d6f59e3932fca95ac2a2f5bfba61e58c3e4ab`. Model diperiksa dari metadata sesi Codex. Tes tanpa cache lulus 212/212 di workspace, 3/3 di benchmark dan 12/12 di pengukuran. Regresi browser, paket, sesi, video, transport dan desktop lulus.

Satu commit untuk tugas desktop pada main tanpa PR. Sesudah tes hanya laporan, status dan graf yang berubah. Mode biasa memakai profil lama. Untuk menonaktifkan pengukuran, jalankan tanpa `--bench`. Untuk kembali ke 0037, balikkan commit 0038 dan ulangi tes desktop.
