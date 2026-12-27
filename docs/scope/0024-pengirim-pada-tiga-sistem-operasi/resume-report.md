# Lanjutan pengembangan 0024

Checkpoint `DEVELOP` dilanjutkan dari `fd2f34f721723dc18a350fe05b8b5d2befaaeabb`. Cabang lokal `main` bersih dan satu commit di depan `origin/main` saat mulai. Commit itu menyimpan laporan awal serta graf. Rancangan tetap dicentang. Belum ada hasil verifikasi, ulasan atau pengujian akhir yang dapat diadopsi.

Koordinator meminta pekerjaan mandiri pada macOS dan Linux. Developer memeriksa matriks peran, jam dan prasyarat Windows. Leader mengintegrasikan perubahan dan menguji kedua sistem. Debugger menyelidiki [pemutaran nada](bugs/BUG-001.md). [Laporan pengembangan](development-report.md) mencatat hasil dan batasnya.

Windows masih belum tersedia. Lanjutkan dari tahap pengembangan dengan membawa penyedia native ke Windows, lalu jalankan rangkaian yang sama pada pengirim Windows. Pertahankan hasil yang masih sesuai dengan revisi sumber. Push dan scope berikutnya menunggu seluruh gate.

## Lanjutan dari df96d5d

Koordinator meminta port yang dapat diperiksa tanpa menjalankan Windows. Pada awal lanjutan ini, main bersih dan empat commit lokal belum dikirim. Developer memeriksa batas FFI dan toolchain. Leader mengintegrasikan port dan menjalankan [cross-build serta regresi](windows-cross.md). Pencarian host tidak diulang.

Tahap Develop tetap terbuka. Berikutnya verifikasi build MSVC dan jalankan pengirim di Windows, lalu lengkapi bukti IPv6 LAN Linux. Seluruh gate tetap berlaku sebelum push dan penerusan ke 0025.

## Uji jaringan virtual Linux dari 88fed07

Cabang main bersih saat dilanjutkan. Tujuh commit lokal hingga `88fed07` menyimpan implementasi dan bukti parsial. Rancangan tetap selesai. Pengujian sebelumnya memakai kontainer tanpa IPv6 non-loopback. Percobaan membuat bridge internal sempat berhenti sebelum kontainer uji berjalan karena engine Kiri berhenti. Pengguna kini mengizinkan Kiri menyala. Langkah berikutnya adalah menguji `--dual` dengan ULA di bridge sementara. Build MSVC dan eksekusi Windows tetap tertunda.

[Pengujian bridge virtual](development-report.md#ac-3-dan-ac-5-ipv6-pada-bridge-virtual-linux) lulus pada keempat skenario. Rute menuju ULA lokal melalui lo membatasi bukti pada satu namespace. Kontainer dan jaringan uji sudah dihapus. Lanjutkan Develop dengan build MSVC dan pengujian langsung di Windows sesuai [daftar prasyarat](windows-cross.md). Verifikasi, ulasan dan uji akhir tetap tertunda.

## Fokus macOS dari 09f7917

Pengguna menunda Linux dan Windows. Delapan commit lokal dari `fd2f34f` sampai `09f7917` berada di main dengan direktori kerja bersih saat dilanjutkan. Rancangan yang sudah diterima tetap berlaku. Kode dan bukti lama dipertahankan. [Verifikasi macOS](development-report.md#verifikasi-macos-pada-09f7917) mencatat hasil khusus pengirim macOS dan batas pengukurannya.

Penerimaan tiga sistem tetap terbuka. Tugas sender pada workflow mencakup ketiganya. Ulasan independen perlu mencakup seluruh perubahan sejak `76d91a8`, termasuk port Windows yang belum dijalankan. Uji akhir macOS mengikuti ulasan. Pengguna mengizinkan push seluruh perubahan setelah gate khusus macOS lulus. Astra menulis kode dan Sol ditunjuk untuk mengulasnya. Persetujuan ini tidak menyatakan dukungan Windows telah terbukti.
