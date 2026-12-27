# Verifikasi statistik sesi 0023

Leader Astra 6.3 menulis perubahan API dan tes. Developer dev23 (Astra 6.3 high menurut metadata Codex) memeriksa migrasi dan menjalankan blood check serta tiga tes 0023 tanpa cache. Setelah penyesuaian keluaran fase pada probe, Leader mengulangi seluruh pemeriksaan berikut pada sumber akhir.

| Kriteria | Tujuan | Hasil pengamatan |
| --- | --- | --- |
| AC-1 | Status sesi dan negosiasi | Bound tanpa hasil dan kedua laju nol. Di callback terminal ICE tetap benar, DTLS, sesi, SCTP dan kanal salah. Setelah callback, stats mengembalikan Closed. Ini juga diuji saat transport sudah dilepas sebelum pengiriman peristiwa terakhir. |
| AC-2 | Antrean dan UDP | Satu keyframe lengkap menghasilkan dua paket. Sebelum pengurasan, nol kiriman. Di peer terukur 800 dan 600 byte video, 120 audio dan 802 RTX. Total lokal video 3 paket dan 2.202 byte. Penolakan frame tidak menaikkan total. Kedua penghitung frame jenuh di maksimum u64. |
| AC-3 | Kontrol dan pembuangan | Satu penolakan kapasitas dan tiga slot gagal memberi empat pembuangan. RR tanpa LSR mempertahankan RTT. NACK lima nomor dihitung sekali. Percobaan SR yang gagal tetap dihitung. Tes RTCP juga memeriksa PLI, FIR dan RTT 62,5 serta 125 ms. |
| AC-4 | Salinan saat pengiriman dan revisi | Lima tugas berbagi Producer. Pembaca yang menunggu saat revisi mendapat PT 112 mono dengan kedua laju 900.000 bit/detik. Setelah tutup, salinan awal tetap PT 111 stereo dan salinan saat audio mati tanpa PT. Tipe SessionStats dan Negotiated tidak membawa identitas privat, isi pesan atau frame. |

Perintah keluar 0 untuk blood check, BLOOD_NO_VERDICT_CACHE=1 blood test (139/139), sh scripts/session-test.sh (14/14), sh scripts/video-test.sh (23/23) dan node scripts/browser-ipv4.mjs --dual --release (4/4). Chromium 161.0.8219.4 mendekode dua gambar, membalas input dan melepas port di loopback dan LAN untuk IPv4 serta IPv6.

Saat menyusun tes, ukuran NAL pertama dikoreksi agar tidak menghitung awalan Annex B. Dua SR dibaca sebelum menunggu NACK. Uji gagal kirim SR dilakukan terakhir karena kegagalan permanen memulai penutupan. Pemeriksaan tambahan blood lint keluar 1 dengan peringatan ekspor publik yang tidak dipakai probe serta saran ukuran VideoFrame yang juga tercatat di 0022. Tidak ada aturan lint yang dinonaktifkan.

## Pemeriksaan tambahan setelah ulasan

Pada salinan terisolasi fcd97d7, Leader menguji kedua saran minor. Tes Main10 memeriksa profile_level_id kosong pada jawaban dan salinan H.265. Callback putus di stop_busy memeriksa confirmed salah dan consent_until kosong. Blood menolak dependensi melalui tautan simbolis, sehingga pengujian memakai salinan include dan lib. Blood check, BLOOD_NO_VERDICT_CACHE=1 blood test -k 0008 (4/4) dan sh scripts/session-test.sh (14/14) kemudian keluar 0. Dua asersi tambahan hanya dijalankan pada salinan tersebut.

Pada checkout utama node scripts/browser-ipv4.mjs --release juga keluar 0 untuk 38 skenario, termasuk identitas tidak cocok, pencabutan dan kedaluwarsa izin. Seluruh diagnostik lint identik dengan hasil di salinan 6eed1d0.
