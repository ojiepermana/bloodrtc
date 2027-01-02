# 0040. Bitrate adaptif Host macOS · in-progress

[Indeks scope](index.md) · [Estimasi bandwidth](0012-estimasi-bandwidth-dan-batas-bitrate.md) · [Statistik sesi](0023-statistik-sesi-untuk-aplikasi.md)

## Tujuan

Saat kapasitas jaringan berubah, Host menyesuaikan target H.264 sambil mempertahankan pilihan pengguna. Pengguna dapat membandingkan target encoder dengan laju video terkirim tanpa membuka log. Sesi tetap menggunakan video, audio dan kanal input yang sama.

Kajian ini memakai [perubahan TailRemote dari acuan lokal sampai ba484300](https://github.com/LewisOrton/tailremote/compare/1ee59df171ee3bb47fc11d02872c69a93b304280...ba4843003d34a8339492f47ee179f2dce0b04249). Dari 153 commit, 16 menyentuh direktori TailRTC. [Penjadwalan paket upstream](https://github.com/LewisOrton/tailremote/blob/ba4843003d34a8339492f47ee179f2dce0b04249/tailrtc/src/bwe/pacer.h) memberi konteks pengembangan. Ambang berikut merupakan pilihan awal BloodRTC untuk diuji.

## Kontrak sesi

1. Mulai dengan batas profil 5–100 Mbps. Host membaca [statistik](../../packages/rtc/session.blood) setiap 250 ms setelah kanal input terbuka. Perubahan otomatis hanya berlaku selama sesi dan tidak disimpan ke profil.
2. Setelah [TWCC](../../packages/rtc/twcc.blood) memberikan sampel baru, turunkan batas minimum estimator dari 75% profil ke 1 Mbps. Gunakan target terbaru untuk [VideoToolbox](../../apps/desktop/host/native/remote.m) hanya saat ada laporan baru. Saat TWCC berhenti, pertahankan target terakhir sampai ada sampel baru atau pengguna menurunkan batas. Hindari koreksi ganda dengan laporan RTCP RR.
3. Tanpa TWCC, gunakan fraksi kehilangan dari blok RR untuk SSRC video yang nomor urut tertingginya maju. Nilai 6/256 atau lebih menurunkan target encoder 20%. Setelah tiga laporan berturut-turut dengan nilai maksimal 2/256, naikkan target setiap laporan bersih sebesar 5% atau 250 kbps, mana yang lebih besar. Abaikan laporan lama dan duplikat. Kebijakan RR ini hanya mengatur encoder. Estimator RTC tetap memakai rentang awalnya.
4. Jangan turunkan target encoder di bawah 1 Mbps atau melampaui batas pengguna. Jika perubahan otomatis ditolak encoder, pertahankan angka terakhir yang berhasil diterapkan. [Panel](../../apps/desktop/host/panel_view.blood) menampilkan target dan laju kirim video termasuk RTX dalam Mbps. Angka kirim mengukur byte yang diterima soket, bukan kecepatan dekode di Viewer.
5. Ketika sesi selesai, hapus statistik dari panel. Mulai sesi berikutnya dengan profil tersimpan. Perubahan resolusi Virtual Retina mempertahankan target encoder aktif.

## Verifikasi

| Kondisi | Bukti yang dicari |
| --- | --- |
| Laporan awal, duplikat, laporan audio dan nomor urut berputar | [Tes RTCP](../../packages/rtc/rtcp_tests.blood) dan [TWCC](../../packages/rtc/bwe_tests.blood) memastikan hanya sampel baru yang mengubah statistik. |
| Kehilangan beruntun dan pemulihan | [Tes Host](../../apps/desktop/host/panel_tests.blood) memeriksa penurunan, kenaikan bertahap dan batas profil. |
| Chromium melalui LAN | `node tests/e2e/tailnet.mjs --lan --retina` memeriksa video sintetis, target yang diterima encoder dan profil di browser. |
| Viewer macOS melalui LAN | `node tests/e2e/tailnet.mjs --viewer --lan` memeriksa video, kontrol, persetujuan dan perubahan profil. |
| Dua Mac pada jaringan uji | Bandingkan dengan f5ad609 di 1080p60, profil 50 Mbps, kapasitas 50 → 10 → 50 Mbps. Ulangi tiga kali dengan dan tanpa audio. Catat target, laju kirim, durasi beku terpanjang, p95 waktu klik hingga gambar berubah dan waktu pulih. |

**Hasil lokal 2 Januari 2027.** Dalam uji Chromium dengan video sintetis di satu Mac, VideoToolbox menerima target 15 Mbps sementara profil tetap 20 Mbps. Skenario Virtual Retina, Opus, kontrol dan lihat saja lulus. Uji Viewer native melalui IP LAN lulus untuk penolakan, sesi tanpa audio, kontrol dan lihat saja. Penurunan akibat kehilangan paket di jalur native diuji dengan laporan buatan pada tes unit. Pengukuran dua Mac masih terbuka.

Tutup scope setelah uji dua Mac menunjukkan perbaikan yang konsisten pada jeda gambar atau respons klik di jaringan terbatas tanpa regresi kontrol dan suara pada LAN stabil. Bila pengukuran berbeda antarpercobaan, ulangi sebelum menetapkan ambang final.

## Urutan pengembangan berikutnya

| Fokus | Tujuan dan uji utama |
| --- | --- |
| Pemulihan RTX dan batas frame | Ukur waktu sampai frame valid pertama setelah kehilangan lintas frame dan soket macet. Bandingkan dengan kehilangan satu paket. |
| Audio saat keyframe | Ukur jeda Opus saat layar bergerak dan permintaan keyframe berulang. Uji pembatasan lonjakan video sebelum menambah RED. |
| Input dan transfer | Pastikan transfer besar tidak menahan pelepasan tombol. Uji drag Finder, klik ganda dan layar Retina. |
| Akses langsung | Rancang TLS dan migrasi izin perangkat sebelum memperluas akses ke jaringan tidak tepercaya. |
| Layar statis dan codec | Bandingkan ketajaman teks setelah gulir dan byte saat diam. Uji HEVC dan HDR setelah kedua ujung mendukung negosiasi dan jalur kembali ke H.264. |
