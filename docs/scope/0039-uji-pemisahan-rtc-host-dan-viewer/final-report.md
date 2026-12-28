# 0039. Pemisahan RTC, Host dan Viewer di macOS

**AC-1 sampai AC-5 lulus** pada satu Mac arm64. Dalam [uji akhir](test-report.md), RTC lulus 201/201 dari cache kosong. Host lulus 6/6 dan Viewer 11/11 pada kedua tata letak Git. Keduanya mengunci revisi RTC yang sama per tata letak dan menjalankan sesi desktop 17 serta 42. Balasan dan gambar cocok. Format signaling dan pilihan yang tidak cocok berhenti sebelum penerapan input.

Tree RTC sementara `54aee26c8992bdf8078ce23500b06fecb9a2bc8e` identik di akar dan subdirektori. Hasil native khusus mesin disertakan sebelum penguncian. Skrip menghapus ketiga repo uji. Workspace kembali lulus 212/212, sesi 22/22, video 28/28 serta Chromium 38 skenario pengirim dan dua skenario Host.

## Pemeriksaan dan batas

Astra memimpin dari main `3474e15193be3c87e89ffaa20e59a513a688221a`. Subagen Astra memeriksa rancangan. Astra dan Sol mengerjakan [implementasi](development-report.md). Dua subagen gpt-6.1-terra high mengulas seluruh diff secara independen. [Ulasan pertama](review-report.md) menemukan akses baca induk. Sol dan Astra menutup [BUG-001](bugs/BUG-001.md). Ulasan kedua menyetujui 30 berkas. Subagen gpt-6.2-sol medium menguji revisi workflow `5957053d946b47e82c37b8303626222cee1ba0f7f2eee60536d7ebf169010057`. Model diverifikasi dari metadata Codex. Setelah tes hanya laporan, status dan graf yang berubah.

Kegagalan sementara tes UDP dan koneksi pada pengembangan tidak terulang pada tes akhir. Penyebabnya belum pasti. Lint masih menghasilkan 12 peringatan dan 19 saran yang sama dengan versi dasar. Penyesuaian jalur probe pada skrip lintas target hanya mempertahankan lokasi sumber. Bukti ini terbatas pada macOS, satu Mac dan IPv4 loopback untuk pasangan native.

Satu commit untuk tugas split di main tanpa PR. Tidak ada penerbitan paket. Untuk kembali ke pemakaian workspace, pertahankan dependensi anggota lokal. Untuk mengembalikan pasangan mandiri, pulihkan manifes dan lock yang sesuai lalu ulangi build serta uji desktop. Untuk membatalkan perubahan di repositori utama, balikkan commit 0039 dan ulangi tes pengirim serta desktop.
