# Uji independen 0040 · 2 Januari 2027

**Lulus lokal.** Sebelum dan sesudah uji, 280 berkas terlacak dari checkout Git `3ee4a6b` (workspace, lockfile, apps, packages, scripts, tailrtc, tests, tools) cocok byte demi byte dengan salinan uji yang memiliki dependensi native. Seluruh perintah berjalan berurutan pada satu Mac dengan identitas dan video sintetis.

| Perintah | Exit | Hasil |
| --- | --- | --- |
| `blood check` | 0 | `ok: check` |
| `blood test` | 1 lalu 0 | Di sandbox 172 gagal dengan RtcError. Setelah akses soket diizinkan, 286 lulus, 205 dieksekusi, 81 dari cache, 0 gagal, 0 dilewati. |
| `node tests/e2e/tailnet.mjs --viewer --lan` | 0 | Penolakan, sesi senyap, kontrol dan lihat saja lulus. Gambar pertama 1023 × 639. |
| `node tests/e2e/tailnet.mjs --lan --retina` | 0 | Virtual Retina 2×, penolakan, audio mati, H.264, Opus, kontrol dan lihat saja lulus. |

Viewer native menguji laporan RR buatan beruntun. Target awal 20 Mbps turun ke 16 Mbps lalu pulih ke 16,8 Mbps setelah tiga laporan bersih. Saat encoder uji menolak 13,44 Mbps, panel tetap menunjukkan 16,8 Mbps. Chromium menegosiasikan TWCC dan VideoToolbox menerima 15 Mbps sementara profil browser tetap 20 Mbps.

Pengguna menunda uji dua Mac. Perbandingan 1080p60 pada kapasitas 50 → 10 → 50 Mbps dengan dan tanpa audio, laju kirim, durasi beku, p95 respons klik dan waktu pulih masih terbuka. Scope tetap dalam pengujian.
