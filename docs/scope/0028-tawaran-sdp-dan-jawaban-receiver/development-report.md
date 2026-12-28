# Verifikasi 0028 pada macOS arm64

Astra menulis spesifikasi, API, tes dan contoh klien di atas `816f67d`. Subagen arsitektur Astra memeriksa asal jawaban dan Sol memeriksa kelengkapan keputusan. Semua commit ditunda sampai seluruh gate selesai sesuai permintaan pengguna.

Sol menjalankan `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` dan `scripts/package-test.sh` pada macOS 27.3.1. Ketiganya keluar dengan kode 0. Workspace dan paket terpisah masing-masing lulus 142 tes. Klien eksternal menerima jawaban yang benar setelah menolak teks yang diubah, lalu menolak replay.

* AC-1 dan AC-2. Klien Blood tambahan dalam workspace sementara dibangun dengan `blood build client.main` dan dijalankan melalui `./client-test`, keduanya keluar 0. Dua pasangan memakai IPv4, port, ICE dan sidik yang konsisten antarbagiannya. H.264 PT 96 dan SCTP disepakati. Pengirim mencapai Checking.
* AC-3 dan AC-4. Klien menolak pertukaran transaksi dan isi, jawaban lama setelah pelepasan, bagian data yang hilang, serta perubahan arah, BUNDLE dan ukuran. Kedua jawaban asli kemudian diterima sekali. Port dapat diikat ulang sesudah proses berhenti. Tes dalam paket menyuntikkan 22 mutasi langsung ke transaksi agar pemeriksa SDP ikut berjalan.

Tidak ada perubahan pada penjawab lama. Uji klien tambahan bersifat sementara. [Tes permanen](../../../packages/rtc/receiver_tests.blood) dan [klien paket](../../../scripts/package-test.sh) tersedia untuk regresi.

Sol menguji pengirim lama melalui `node scripts/browser-ipv4.mjs --host --release` (exit 0). Chromium 161.0.8219.4 mendekode dua frame AB dan menerima `pong:17` di kanal input. Host menolak control dan melepaskan port dalam kedua skenario. Setelah staging, Astra mengulang check, 142 tes workspace dan paket serta klien eksternal dengan sukses.
