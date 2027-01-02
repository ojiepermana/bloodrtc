# Implementasi lokal 0040

Commit `f5da48e` pada main mengubah Host, RTC, tes LAN dan dokumentasi. Astra menulis implementasi awal. Sol memperbaiki pemrosesan RR beruntun. Architect memeriksa kontrak sesi yang sudah ada. Tidak ada migrasi profil. Bila perlu, batalkan perubahan RTC dan Host bersamaan karena satuan bitrate pada antarmuka native berubah.

| Pemeriksaan Developer | Hasil |
| --- | --- |
| RR video berurutan | Dua laporan bersih lalu 6 dan 0 menurunkan 50 ke 40 Mbps. Dua laporan bersih berikutnya menghasilkan 42 Mbps. |
| `blood check` dan `blood test` | Keduanya keluar 0 dengan izin soket lokal. Seluruh 286 tes lulus dalam salinan terisolasi. |
| `node tests/e2e/tailnet.mjs --lan --retina` | Keluar 0. VideoToolbox menerima 15 Mbps dan profil tetap 20 Mbps. |
| `node tests/e2e/tailnet.mjs --viewer --lan` | Keluar 1 di direktori bersama akibat perubahan Viewer pada pemeriksaan baris 164. Keluar 0 pada salinan terisolasi. |
| `./scripts/build-host-macos.sh` | Keluar 0. Host terpasang dan dimulai ulang. Tanda tangan valid dan isi bundle cocok. |

Sesi verifikasi mencocokkan 279 berkas salinan uji dengan commit. Seluruh 6 tes khusus 0040 lulus. Belum ada data dua Mac untuk menilai dampak terhadap waktu beku dan latensi klik.
