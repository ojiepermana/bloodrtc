# 0003 · Verifikasi jawaban SDP

Perubahan pada `main` sejak `aefa3d8` mencakup implementasi `4a41530` dan pengujian `f20f3e5`. Rancangan [0003](../../specs/0003-jawaban-sdp-untuk-beberapa-bagian-media.md) sudah dicentang. Developer GPT-6.3 Astra (high) mengerjakan tugas implementasi terkoordinasi. Leader Astra mengintegrasikan perubahan, menulis tes dan menjalankan verifikasi. Metadata proses Codex mengonfirmasi model dan tingkat penalaran Developer. Pemilik proyek memilih Sol untuk ulasan independen.

## Bukti saat aplikasi berjalan

Pada macOS 27.3.1 arm64, `node scripts/browser-ipv4.mjs` menjalankan Chromium 161.0.8219.4 melalui Playwright dan menjalankan [probe Blood](../../../probe.blood) sebagai proses terpisah. Percobaan `eee4120e-835f-4a2d-b09c-2b3e3dc10be2` memakai dua gambar sintetis H.264. Perantara UDP hanya membaca header RTP. Isi SDP dan kredensial tidak dicatat.

| Kriteria | Yang diperiksa | Yang teramati |
| --- | --- | --- |
| AC-1 | Pertahankan posisi, jenis, MID dan format pertama bagian yang ditolak. | Pada `wire/extra`, audio 0 dan video kedua 2 berport nol. Video 1 aktif. Grup hanya memuat 1. Dua gambar tampil. |
| AC-2 | Aktifkan audio `bundle-only` berport nol dan tempatkan kandidat pada pemimpin grup. | Pada `wire/bundle`, urutan media 0 1 2 dan grup 1 0 2. Satu kandidat pada video. Chromium memasang jawaban, audio dan video menjadi `recvonly`, kanal membalas pesan. Versi awal `aefa3d8` gagal pada pemeriksaan urutan ini. |
| AC-3 | Cocokkan paket pertama dan kiriman setelah koneksi. | PT 112, waktu 90.000, ID playout 9 pada `bundle` dan 5 pada `extra`, ID TWCC 3 pada keduanya. Masing masing 12 paket media dan dua gambar terdekode. Pada `wire/inactive`, hasil kirim `Disabled`, nol paket media dan satu balasan kanal. |
| AC-4 | Setelah kegagalan utuh, jawab tawaran benar pada sesi yang sama. | Kedua skenario aktif mencatat `RETRIED`. MID ganda memberi `InvalidOffer`, profil RTP/AVP memberi `NoVideo`. Port dan tahap `Bound` tetap, tawaran berikutnya terhubung. |

## Pengujian otomatis

[12 tes baru](../../../sdp_tests.blood) menguji keluaran API untuk pemilihan format, arah, RTX, umpan balik, ekstensi, batas parser, kegagalan serialisasi dan percobaan ulang. Tiga skenario Chromium baru memperluas [16 skenario IPv4](../../../scripts/browser-ipv4.mjs). Pengiriman Opus, pengiriman ulang RTX, pemecahan NAL HEVC dan pengujian lintas perangkat masih mengikuti scope lanjutan.

Semua perintah berikut berakhir dengan kode 0 di akar paket.

| Perintah | Hasil |
| --- | --- |
| `cc -Wall -Wextra -Werror -I.rtc-deps/include -fsyntax-only native/*.c` | Kedua berkas C lulus |
| `blood check` dan `blood lint` | Paket valid, 0 temuan |
| `blood test` | 29 lulus, termasuk 6 hasil dari cache |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 29 dijalankan, 29 lulus |
| `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` | 29 dijalankan, 29 lulus |
| `node --check scripts/browser-ipv4.mjs` dan `node scripts/browser-ipv4.mjs` | Sintaks valid, 19 skenario lulus termasuk LAN, penolakan 403 dan kedaluwarsa izin |

Verifikasi AC-1 sampai AC-4 lulus. Kotak pengembangan, ketiga butirnya dan verifikasi ditandai pada [scope](../0003-jawaban-sdp-untuk-beberapa-bagian-media.md). Ulasan independen dan pengujian ulang berikutnya memiliki laporan tersendiri.

## Perbaikan sesudah ulasan pertama

Reviewer Sol menemukan dua benturan dalam grup dan satu kekurangan cakupan. Developer Astra memperbaiki pemilihan PT Opus serta validasi ID ekstensi. Leader menambahkan empat tes. Rincian ada di [BUG-001](bugs/BUG-001.md), [BUG-002](bugs/BUG-002.md) dan [BUG-003](bugs/BUG-003.md).

Pada salinan sumber `25b8bac`, 3 dari 16 tes 0003 gagal sesuai temuan. Setelah perbaikan, 16 dari 16 lulus. `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` dan `blood lint` berakhir dengan kode 0, masing masing suite menjalankan 33 tes tanpa cache. Lint tidak menemukan masalah.

Pengulangan tiga skenario pertama dari `scripts/browser-ipv4.mjs` melalui salinan sementara `node focused.mjs` berakhir dengan kode 0 pada percobaan `70d5ec64-23c9-472f-a724-a618e32ee54e`. PT 112, ID jeda 9 lalu 5, ID TWCC 3, tampilan merah lalu biru, dan nol kiriman saat video mati tetap sesuai. Tester menjalankan seluruh suite pada revisi setelah persetujuan ulang.

## Penulisan desimal PT

Sesudah perbaikan grup, uji dengan probe rilis pada `8ca7e2d` meluluskan seluruh 19 skenario (percobaan `dfcad512-0468-432a-aca9-1ce89659a8ca`). Reviewer mengonfirmasi ketiga perbaikan awal dan menemukan [BUG-004](bugs/BUG-004.md). Dua tes tambahan mereproduksi masalah. Developer Astra memperbaiki pemetaan nomor dan menguji empat variasi melalui probe.

Sesudah koreksi terakhir, 18 tes 0003 lulus. Semua 35 tes paket lulus tanpa cache pada mode bawaan dan native rilis. Pemeriksaan `blood check`, `blood lint` dan `git diff --check` lulus. Tiga skenario Chromium yang sama kembali lulus lewat `node focused.mjs` (percobaan `33218bd4-4e96-4e9d-a53b-28cc97971146`). Semua perintah berakhir dengan kode 0.
