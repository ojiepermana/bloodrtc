# Hasil lokal 0040 pada 2 Januari 2027

**Review dan tes lokal lulus. Scope tetap terbuka untuk pengukuran dua Mac.** Pengujian sintetis membuktikan perubahan target encoder. Dampaknya pada durasi gambar beku dan respons klik di jaringan terbatas masih belum diketahui.

| Tahap | Hasil |
| --- | --- |
| Architect, GPT 6.3 Astra | Menemukan kemungkinan laporan kehilangan tertutup laporan bersih dalam interval 250 ms. |
| Developer, GPT 6.2 Sol | Melanjutkan kode Astra. Commit `f5da48e` menghubungkan statistik RTC, Host dan VideoToolbox serta mempertahankan urutan RR. [Hasil pengembangan](development-report.md) |
| Reviewer, GPT 6.1 Terra | Meminta bukti jalur RR sampai encoder. Sol menambahkan tes di `3ee4a6b`. Terra menyetujui seluruh 18 berkas setelah review ulang. [Laporan review](review-report.md) |
| Tester, GPT 6.2 Sol | Memeriksa 280 berkas terhadap `3ee4a6b`. Seluruh 286 tes Blood dan kedua skenario LAN lulus. [Hasil uji](test-report.md) |

Target native turun dari 20 ke 16 Mbps lalu pulih ke 16,8 Mbps. Setelah penolakan 13,44 Mbps, nilai panel tetap 16,8 Mbps. Chromium mempertahankan profil 20 Mbps saat VideoToolbox menerima 15 Mbps.

Kedua commit berada di main lokal. Tidak ada push atau PR. [Catatan kelanjutan](resume-report.md) menjelaskan isolasi perubahan Viewer dan Gateway. Jika perlu membatalkan fitur, batalkan commit tes lalu implementasi, termasuk perubahan antarmuka native dan pemanggilnya.

## Pengukuran tersisa

Bandingkan dengan `f5ad609` pada dua Mac, 1080p60, profil 50 Mbps dan kapasitas 50 → 10 → 50 Mbps. Jalankan tiga kali dengan audio dan tiga kali tanpa audio. Catat target, laju kirim, durasi beku terpanjang, p95 respons klik dan waktu pulih. Ikuti [syarat penutupan](../0040-bitrate-adaptif-host-macos.md#verifikasi) sebelum menetapkan ambang final.
