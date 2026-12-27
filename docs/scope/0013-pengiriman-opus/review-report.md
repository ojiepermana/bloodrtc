# Ulasan scope 0013, main, 2026-12-27

**Peninjau** `review13`, subagen independen untuk tugas `opus`. Penulis implementasi dan pengujian memakai Astra 6.3 sesuai [laporan pengembangan](development-report.md).

**Cakupan** 15 berkas dalam tiga commit di `main`, rentang `239898a..bcf09fa`. Sebelum ulasan, indeks dan pohon kerja bersih, termasuk pemeriksaan berkas baru.

**Putusan** Approve with nits.

## Ringkasan

Sesi menyalin Opus ke antrean terpisah dan mengirimnya sebelum paket video biasa maupun perbaikan RTX. Peer menerima audio saat kredit video negatif. Penghitung sesi dan laporan RTCP hanya bertambah ketika soket menerima datagram. Ada satu celah kecil pada cakupan uji kegagalan soket.

## Minor

### Hasil UDP negatif belum diuji lewat jalur audio, `media.blood:62` dan `scripts/video-test.sh:51`

**Masalah.** Simulasi `EAGAIN` menghasilkan nilai nol dari penyedia. Cabang `sent < 0` membedakan kegagalan tujuan dari kerusakan soket melalui pemeriksaan status transport. Uji di `transport_tests.blood:349` memanggil fungsi pembantu secara langsung, sedangkan cabang ini keluar lebih awal.

**Dampak.** Perubahan yang menutup sesi saat satu tujuan gagal atau mengabaikan soket rusak dapat lolos dari uji kehilangan awal. Penelusuran `native/transport.c:236` dan `session.blood:269` menunjukkan pemisahan alasan yang benar pada revisi ini.

**Saran.** Anda dapat memperluas simulasi UDP untuk memeriksa bahwa `ENETUNREACH` pada paket audio pertama tetap memungkinkan paket kedua tiba dengan hitungan satu, sedangkan `EBADF` menghasilkan satu peristiwa `Disconnected(.Io)`. Saran ini dapat ditindaklanjuti setelah integrasi.

## Kekuatan dan bukti pengujian

* **AC-1.** [Tes negosiasi](../../../audio_tests.blood) membedakan izin, petunjuk stereo dari tawaran dan nilai jawaban. PT 113 terpilih meski PT 111 muncul lebih awal di baris media. [Tes penerima](../../../scripts/video-test.sh) membuka video saat audio absen, memakai codec lain atau arahnya menolak audio.
* **AC-2.** Tes membaca 64 timestamp sesuai urutan setelah panggilan ke 65 ditolak. Muatan 1 dan 1.200 byte menghasilkan 23 dan 1.222 byte di jaringan. Paket kosong dan 1.201 byte tetap memberi kesalahan ukuran ketika antrean penuh.
* **AC-3.** Peer membuka PT 111 pada SSRC audio dengan waktu 48.000 dan 48.960, sesudah buffer asal diubah. Kredit video tetap −500 dan riwayat RTX kosong. [Perbaikan BUG-001](bugs/BUG-001.md) memberi ruang sebelum perputaran pertama. Tes memeriksa kehilangan awal secara terpisah dari urutan 65.535 lalu 0 saat peer menerima kedua paket.
* **AC-4.** Sesudah `EAGAIN`, peer hanya menerima paket kedua dengan marker. Statistik menunjukkan satu paket dan 25 byte. Laporan pengirim mencatat tiga oktet Opus serta waktu 48.960. Pengirim dapat mengisi kembali 64 slot. Tes juga memeriksa pembuangan slot yang versinya usang atau audionya dinonaktifkan.

Peninjau menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0013'` dengan 4 dari 4 tes lulus dan `scripts/video-test.sh` dengan 13 dari 13 tes lulus. `git diff --check 239898a..bcf09fa` lulus. Bukti Chromium dan Main10 tersedia dalam [laporan pengembangan](development-report.md).

## Tindak lanjut Leader

Metadata Codex mengonfirmasi Sol 6.2 high sebagai peninjau. Leader menjalankan dua variasi sementara dari `scripts/video-test.sh` pada `bcf09fa`. Masing-masing mengganti EAGAIN pertama pada PT 111 dengan kesalahan berikut. Untuk ENETUNREACH, peer membuka paket kedua dan statistik mencatat satu datagram. Untuk EBADF, poll pertama melaporkan Disconnected(Io), poll berikutnya memberi Closed, antrean kosong dan jumlah kiriman nol. Kedua variasi lulus 13/13. Pemeriksaan tambahan ini tidak tersimpan sebagai tes regresi permanen.

* [x] Ulasan independen AC-1 sampai AC-4 selesai. Tidak ada penghambat.
