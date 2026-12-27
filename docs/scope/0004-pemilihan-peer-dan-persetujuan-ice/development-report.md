# 0004 · Pemilihan peer dan persetujuan ICE

**Pengembangan dan verifikasi lulus pada 27 Desember 2026.** Tugas `ice` di `main` menggunakan [rancangan yang sudah dicentang](../0004-pemilihan-peer-dan-persetujuan-ice.md) dan [empat kriteria penerimaan](../../specs/0004-pemilihan-peer-dan-persetujuan-ice.md). Basis Git `09f98d6`.

Subagent Developer GPT-6.3 Astra (high) mengerjakan [ICE](../../../ice.blood) dan [sesi](../../../session.blood) pada `dc63375`. Leader GPT-6.3 Astra (ultra) menulis [tes Blood](../../../ice_tests.blood), [probe](../../../probe.blood) dan [skenario Chromium](../../../scripts/browser-ipv4.mjs) pada `70e31d6`. Metadata model diperiksa di Codex. Pengerjaan kode memakai tugas terkoordinasi dengan panduan logika `develop`. Penulisan tes dan pemeriksaan perilaku berjalan di thread utama.

## Bukti perilaku

| Kriteria | Cara memeriksa | Hasil yang diamati |
| --- | --- | --- |
| AC-1 | Terima permintaan tanpa nominasi di dua soket UDP, lalu balik urutan pada `wire/outgoing` | `poll` memilih jalur tanpa membuka kiriman. Saat permintaan browser ditahan, balasan Chromium memilih jalur dengan `nominated=false confirmed=true`. Video merah dan biru tampil serta pesan dibalas. |
| AC-2 | Beri waktu 12 ms untuk balasan. Coba IP, port, sandi, panjang dan ID yang keliru. Isi 129 transaksi. | Hanya jawaban yang sesuai memberi RTT 12 ms dan batas 30.000 ms berikutnya. Transaksi calon tertua gugur. Transaksi aktif tetap bisa dijawab. `wire/replay` mencatat nol datagram aplikasi sebelum izin. |
| AC-3 | Tambah calon tiap 250 ms selama 35 detik pada jam uji. Jawab tiap pemeriksaan aktif dalam 10 ms. Uji juga 29.999 dan 30.000 ms tanpa perpanjangan. | Selang antar pemeriksaan aktif 4 sampai 6 detik. Pada batas waktu, balasan terlambat dan video tertunda tidak diproses. `wire/expire` menghasilkan satu `ConsentExpired` setelah enam jawaban pembaruan ditahan. `wire/revoke` menghasilkan satu `ConsentRevoked`. Keduanya mencatat `early=0`, `late=0` dan port berhasil diikat ulang. |
| AC-4 | Tolak calon B, lalu tolak tujuan aktif A. Ulangi ID yang sudah dipakai dan balas pemeriksaan lama. | `wire/candidate403` berhenti memeriksa B, tetap menampilkan dua gambar dan membalas pesan. Penolakan yang memakai ID sukses tidak memutus A. Setelah A dicabut, jawaban tertunda tidak menghidupkan sesi. |

## Cara mengulang

Semua perintah berikut berakhir dengan kode 0. Gunakan [lingkungan uji lokal](../../../README.md#menjalankan-sesi-ipv4) dengan dependensi native yang sudah disiapkan.

| Perintah | Hasil |
| --- | --- |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Sintaks C lulus |
| `blood check` dan `blood lint` | Lulus, nol temuan |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 43 lulus, 0 gagal, 0 dilewati |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 43 lulus, 0 gagal, 0 dilewati |
| `blood build --release bloodrtc.probe.main` dengan keluaran sementara | Probe berhasil dibangun |
| `node --check scripts/browser-ipv4.mjs` | Sintaks lulus |
| `node scripts/browser-ipv4.mjs` | 22 dari 22 lulus pada Chromium 161.0.8219.4, percobaan `1245a3ad-8f7f-4f6d-bd2b-934b8152d023` |

Delapan tes Blood dan tiga skenario Chromium ditambahkan. Tes kedelapan memeriksa pencabutan melalui `poll` di dua soket. Penambahan tes itu tidak mengubah probe atau kode produksi. Pemeriksaan terminal mencakup video dan DataChannel yang tersedia saat ini. Pengiriman Opus, RTX dan laporan kontrol keluar mengikuti scope masing-masing. Pengujian berjalan pada satu Mac dengan IPv4.
