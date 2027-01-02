# 0004 · Pemilihan peer dan persetujuan ICE

**Pengembangan dan verifikasi lulus pada 27 Desember 2026.** Tugas `ice` di `main` menggunakan [rancangan yang sudah dicentang](../0004-pemilihan-peer-dan-persetujuan-ice.md) dan [empat kriteria penerimaan](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md). Basis Git `09f98d6`.

Subagent Developer GPT-6.3 Astra (high) mengerjakan [ICE](../../../packages/rtc/ice.blood) dan [sesi](../../../packages/rtc/session.blood) pada `dc63375`. Leader GPT-6.3 Astra (ultra) menulis [tes Blood](../../../packages/rtc/ice_tests.blood), [probe](../../../tools/probes/probe.blood) dan [skenario Chromium](../../../scripts/browser-ipv4.mjs) pada `70e31d6`. Metadata model diperiksa di Codex. Pengerjaan kode memakai tugas terkoordinasi dengan panduan logika `develop`. Penulisan tes dan pemeriksaan perilaku berjalan di thread utama.

## Bukti perilaku

| Kriteria | Cara memeriksa | Hasil yang diamati |
| --- | --- | --- |
| AC-1 | Terima permintaan tanpa nominasi di dua soket UDP, lalu balik urutan pada `wire/outgoing` | `poll` memilih jalur tanpa membuka kiriman. Saat permintaan browser ditahan, balasan Chromium memilih jalur dengan `nominated=false confirmed=true`. Video merah dan biru tampil serta pesan dibalas. |
| AC-2 | Beri waktu 12 ms untuk balasan. Coba IP, port, sandi, panjang dan ID yang keliru. Isi 129 transaksi. | Hanya jawaban yang sesuai memberi RTT 12 ms dan batas 30.000 ms berikutnya. Transaksi calon tertua gugur. Transaksi aktif tetap bisa dijawab. `wire/replay` mencatat nol datagram aplikasi sebelum izin. |
| AC-3 | Tambah calon tiap 250 ms selama 35 detik pada jam uji. Jawab tiap pemeriksaan aktif dalam 10 ms. Uji juga 29.999 dan 30.000 ms tanpa perpanjangan. | Selang antar pemeriksaan aktif 4 sampai 6 detik. Pada batas waktu, balasan terlambat dan video tertunda tidak diproses. `wire/expire` menghasilkan satu `ConsentExpired` setelah enam jawaban pembaruan ditahan. `wire/revoke` menghasilkan satu `ConsentRevoked`. Keduanya mencatat `early=0`, `late=0` dan port berhasil diikat ulang. |
| AC-4 | Tolak calon B, lalu tolak tujuan aktif A. Ulangi ID yang sudah dipakai dan balas pemeriksaan lama. | `wire/candidate403` berhenti memeriksa B, tetap menampilkan dua gambar dan membalas pesan. Penolakan yang memakai ID sukses tidak memutus A. Setelah A dicabut, jawaban tertunda tidak menghidupkan sesi. |

## Cara mengulang

Semua perintah berikut berakhir dengan kode 0. Gunakan [lingkungan uji lokal](../../panduan-rtc.md#menjalankan-sesi-ipv4) dengan dependensi native yang sudah disiapkan.

| Perintah | Hasil |
| --- | --- |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Sintaks C lulus |
| `blood check` dan `blood lint` | Lulus, nol temuan |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 43 lulus, 0 gagal, 0 dilewati |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 43 lulus, 0 gagal, 0 dilewati |
| `blood build --release streamlyrtc.probe.main` dengan keluaran sementara | Probe berhasil dibangun |
| `node --check scripts/browser-ipv4.mjs` | Sintaks lulus |
| `node scripts/browser-ipv4.mjs` | 22 dari 22 lulus pada Chromium 161.0.8219.4, percobaan `1245a3ad-8f7f-4f6d-bd2b-934b8152d023` |

Delapan tes Blood dan tiga skenario Chromium ditambahkan. Tes kedelapan memeriksa pencabutan melalui `poll` di dua soket. Penambahan tes itu tidak mengubah probe atau kode produksi. Pemeriksaan terminal mencakup video dan DataChannel yang tersedia saat ini. Pengiriman Opus, RTX dan laporan kontrol keluar mengikuti scope masing-masing. Pengujian berjalan pada satu Mac dengan IPv4.

## Perbaikan setelah ulasan pertama

Subagent Developer GPT-6.3 Astra (high) memperbaiki dua jalur produksi di `3961c23`. Leader menambahkan lima tes regresi di `71968ed`. Pada salinan `161fc27` dengan tes baru, dua kasus pemberitahuan dan satu kasus jadwal gagal. Kedua mode Blood pada kode perbaikan menjalankan 48 tes tanpa cache. Seluruhnya lulus, termasuk 13 tes 0004. Pemeriksaan C, `blood check`, `blood lint` dan pemeriksaan sintaks JavaScript kembali lulus dengan kode 0.

* [BUG-001](bugs/BUG-001.md) memastikan satu peristiwa terminal tetap tersedia saat fungsi kirim mendeteksi kedaluwarsa sebelum pemanggilan `poll` berikutnya atau di dalam callback.
* [BUG-002](bugs/BUG-002.md) menguji lima bentuk atribut STUN yang cacat dengan integritas dan fingerprint yang dihitung ulang.
* [BUG-003](bugs/BUG-003.md) memisahkan waktu percobaan terakhir untuk jadwal, waktu transaksi yang dijawab untuk RTT dan waktu penerimaan untuk batas izin.
* [BUG-004](bugs/BUG-004.md) mempertahankan penundaan publikasi DTLS sesuai spesifikasi 0023 dan menambahkan tes keadaan sebelum izin, sesudah izin dan setelah ditutup.

Pengulangan `node scripts/browser-ipv4.mjs` pada sumber `71968ed` berakhir dengan kode 0. Percobaan `39177824-cdb1-4b3d-a9ea-e6a840816b2e` meluluskan 22 dari 22 skenario. Jalur `outgoing` terpilih sebelum nominasi. Pada `candidate403` dan `replay` kedua gambar dan balasan pesan sampai. Jalur `revoke` dan `expire` masing-masing menerbitkan satu pemberitahuan putus tanpa datagram aplikasi yang terlambat.

## Verifikasi revisi 3807aa5

Subagent Developer GPT-6.3 Astra (high) mengatasi [BUG-005](bugs/BUG-005.md). Leader menambahkan tes dua tujuan. Sebelum perubahan, waktu tunggu pada 1.049 ms turun ke 1 ms karena jadwal lama masih terpasang. Setelah perbaikan, kedua arah pemilihan mempertahankan batas berikutnya pada 1.250 ms. Pengujian mencakup waktu tunggu dan datagram yang diterima B.

Kedua mode Blood menjalankan **49 tes tanpa cache**, termasuk 14 tes khusus 0004. Semua lulus tanpa kegagalan atau tes yang dilewati. Pemeriksaan C, `blood check`, `blood lint`, `node --check scripts/browser-ipv4.mjs` dan `node scripts/browser-ipv4.mjs` berakhir dengan kode 0. Percobaan Chromium `9e8fb269-f4dd-4b58-bb37-8c72bcb74380` meluluskan seluruh 22 skenario, termasuk pemilihan keluar, penolakan calon dan transaksi berulang. Pencabutan dan kedaluwarsa masing-masing menghasilkan satu pemberitahuan putus dan nol datagram aplikasi terlambat.
