# Pengujian awal pengirim pada tiga sistem operasi

**Blocked pada tahap pengembangan.** [Scope 0024](../0024-pengirim-pada-tiga-sistem-operasi.md) mensyaratkan [bukti eksekusi di tiga sistem](../../specs/0024-pengirim-pada-tiga-sistem-operasi.md). Windows belum tersedia. Hasil di bawah berasal dari `main` pada `76d91a8bb530ae8392cc1d912851cb1f758e9747`. Rancangan sudah dicentang. Ulasan independen dan pengujian akhir belum dimulai.

## Lingkungan dan cara mengulang

Kedua pengirim memakai Apple M4 Pro, Blood 0.0.23, OpenSSL 3.5.10 untuk DTLS, libSRTP 2.8.3 dan usrsctp 0.9.5.0 dari [skrip penyiapan](../../../scripts/prepare-rtc.sh). Pengujian Blood memakai mode uji dengan peer lokal dan gangguan terkontrol. Pengujian Chromium menjalankan [probe](../../../probe.blood) dengan `--release` dan gambar sintetis. Tiap baris menyimpan ringkasan bukti lokal tanpa SDP, isi pesan pengguna atau alamat LAN.

### macOS 27.3.1, build 26C91

Darwin 27.3.0 arm64, Blood `d1b78d0b`, Apple Clang 21.0.0, Node.js 26.15.1 dan Chromium 161.0.8219.4. LAN menggunakan alamat antarmuka pada komputer yang sama.

| run_id | Perintah | Keluar | Pengamatan |
| --- | --- | --- | --- |
| rtc24-mac-76d91a8 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `sh scripts/session-test.sh`, `sh scripts/video-test.sh` | 0 masing masing | Pemeriksaan berhasil. 139/139, 14/14 dan 23/23 lulus. |
| ec9e5dd2-1d43-4b63-a145-7c7c8167f65e | `node scripts/browser-ipv4.mjs --dual --release` | 0 | Empat jalur IPv4 dan IPv6 pada loopback dan LAN. Setiap sesi mendekode dua gambar AB, menerima satu input dan melepas port. |
| c717e9cd-b679-4c6f-b9a9-8bec28e62cab | `node scripts/browser-ipv4.mjs --migration --release` | 0 | Kedua arah migrasi loopback mempertahankan urutan RTP, empat paket sebelum dan empat sesudah perpindahan. |
| 92386a40-5fec-40a2-972f-9a9366a5424d | `node scripts/browser-ipv4.mjs --release` | 0 | 38 skenario IPv4 lulus. Pada kedua peran DTLS, bundle menghasilkan dua gambar dan 50 paket Opus. Penutupan dari callback melepas port. Pada kedaluwarsa izin, peer mencatat nol paket terlambat. |

### Linux dalam Kiri

Debian 12 aarch64, kernel 6.18.58, Blood `2104e071`, Node.js 26.10.0. Kontainer `node:26.10.0-bookworm-slim` menggunakan salinan sumber dari Git dan hasil build lokal `JOBS=8 sh scripts/prepare-rtc.sh`. IPv6 tersedia pada loopback saja. Percobaan pertama `blood test` keluar 2 karena Clang belum terpasang. Seluruh 139 tes ditolak sebelum eksekusi.

Pengulangan memakai Clang dan LLD 19.1.7, Chromium Debian 156.0.8078.159, FFmpeg sistem dan Playwright 1.66.1. Playwright menjalankan Chromium sistem melalui symlink pada jalur executable di kontainer.

| run_id | Perintah | Keluar | Pengamatan |
| --- | --- | --- | --- |
| rtc24-linux-76d91a8 | `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test`, `sh scripts/session-test.sh`, `sh scripts/video-test.sh` | 0 masing masing | Pemeriksaan berhasil. 139/139, 14/14 dan 23/23 lulus. |
| cfd4f4f6-3126-4098-9c73-4873876366a9 | `node scripts/browser-ipv4.mjs --migration --release` | 0 | Dua arah migrasi loopback lulus dengan dua gambar, dua input, urutan RTP kontinu dan port bebas per sesi. |
| d08cb585-a33a-4ef0-8497-bb2b907b5acf | `node scripts/browser-ipv4.mjs --release` | 0 | 38 skenario IPv4 lulus di loopback dan jaringan kontainer. Kedua peran DTLS dengan bundle menerima dua gambar dan 50 paket Opus. Saat izin kedaluwarsa, tidak ada paket terlambat. |

### Windows

**Blocked.** Pada pemeriksaan awal, penyedia FFI bergantung pada POSIX. Setelah `df96d5d`, [port Windows x64](windows-cross.md) berhasil ditautkan lewat LLVM-MinGW. Build native MSVC dan eksekusi pada Windows masih menunggu lingkungan yang sesuai. Hasil regresi sesudah port dan batas bukti tercatat di laporan tersebut.

## Lanjutan pada macOS dan Linux

Hasil berikut menggantikan daftar kekurangan awal untuk kedua pengirim. Pengujian memakai sumber kerja di atas `fd2f34f721723dc18a350fe05b8b5d2befaaeabb` sebelum commit lokal. SHA-256 masukan adalah `c6b93fcf70d7ef807327abf5da16129e2da4b7791f4901d3245322606056de17`. Urutkan berkas reguler `*.blood`, `native/*.c` dan `scripts/*` menurut jalur. Untuk setiap berkas, gabungkan jalur relatif, NUL, isi dan NUL. Lingkungan, penyedia serta versi browser mengikuti catatan awal. Tidak ada perubahan pada kode acuan TailRTC.

### AC-1 dan AC-4. Enam siklus dalam satu proses

`node scripts/browser-ipv4.mjs --platform --release` keluar 0 pada ketiga lingkungan berikut. Setiap baris memakai satu proses pengirim, enam peer Chromium baru dan loopback IPv4. [Probe](../../../probe.blood) menunggu pengukuran sebelum membuat sesi dan setelah pelepasan selesai. [Harness](../../../scripts/browser-ipv4.mjs) menghitung deskriptor bernomor lewat `lsof` pada macOS dan `/proc/<pid>/fd` pada Linux. Semua port dapat diikat ulang ketika proses masih hidup.

| Pengirim | run_id | Deskriptor awal dan akhir setiap siklus | Jumlah pengamatan nada per sesi media |
| --- | --- | --- | --- |
| macOS | 5e663d55-b052-41b4-a5dd-049e837346c2 | 3 dan 3 | 34, 37, 37, 37 |
| Linux | 476971ac-58a0-47e5-bd48-95c4c8dd5020 | 3 dan 3 | 37, 36, 36, 36 |
| Linux khusus IPv4 | b62aa9cf-b449-45c4-8e18-0338474035a0 | 3 dan 3 | 36, 37, 36, 37 |

Urutannya adalah sesi media pasif, media aktif, tutup dari callback, media pasif, gagal mencocokkan identitas peer, lalu media aktif. Keempat sesi media menampilkan gambar merah dan biru, menerima ping dan membalas pong. Saat terhubung, aplikasi mengubah kedua batas dari 4.000.000 ke 900.000 bit/detik. Statistik menunjukkan target dan laju tersedia 900.000 saat pengiriman audio, 50 paket Opus terkirim serta video terkirim. Peer menerima laporan kedua trek. Puncak spektrum 1.007,8125 Hz berada dalam toleransi 25 Hz untuk nada 1 kHz. [BUG-001](bugs/BUG-001.md) mencatat kegagalan awal dan perbaikannya.

Pada kontainer khusus IPv4, `net.ipv6.conf.all.disable_ipv6` dan `net.ipv6.conf.default.disable_ipv6` bernilai 1. Loopback juga melaporkan 1 dan `/proc/net/if_inet6` kosong. Percobaan pertama gagal saat build karena cache Blood pada lapisan kontainer lama menghasilkan errno 18. Pengulangan memakai HOME dan salinan kerja baru dalam kontainer.

### AC-2 dan AC-3. Peer terkontrol, jam dan jaringan

Perintah berikut keluar 0 di macOS dan Linux. Uji Main10 memakai PyAV dari `.blood/hevc/bin/python` di macOS dan `PYTHON=/usr/bin/python3` di Linux.

| Perintah | Hasil pada setiap sistem |
| --- | --- |
| `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` | Pemeriksaan paket dan 139 dari 139 tes lulus. |
| `sh scripts/session-test.sh` | 15 dari 15 lulus. Simulasi interupsi mengurangi sisa waktu tunggu dan sinyal produsen membangunkan soket. Termasuk fallback IPv4 saat bind dua keluarga gagal dan filter Tailscale dengan alamat sintetis. |
| `STREAMLY_REAL_SUSPEND=1 sh scripts/video-test.sh --main10` | 26 dari 26 lulus. Dua peran DTLS dikalikan H.264, H.265 Main dan Main10 menghasilkan enam penerimaan payload SRTP yang cocok. Dekode Main10 terpisah menghasilkan PT 110, yuv420p10le, 128 × 96, Y 513. Termasuk perubahan kalender dan galat kirim sementara. |
| `node --test scripts/platform-evidence.test.mjs` | Validator menerima contoh lengkap dan menolak delapan variasi cacat, termasuk versi penyedia hilang dan kompilasi saja. |

[Transport](../../../native/transport.c) memakai `mach_continuous_time` di macOS dan `CLOCK_BOOTTIME` di Linux untuk mengukur umur izin. [ICE](../../../ice.blood) membawa waktu verifikasi saat migrasi. [Sesi](../../../session.blood) mempertahankan tenggat monoton biasa dan memeriksa jam tambahan sebelum mengirim. Jika waktu tidak tersedia, mundur atau mencapai 30 detik, izin berakhir.

[Uji penangguhan](../../../scripts/video-test.sh) menahan keluaran video dan pesan lalu menghentikan penjadwalan pemilik sesi selama 31 detik dengan jam media dibekukan. Saat pengiriman dibuka kembali, poll menghasilkan `ConsentExpired` dan peer tidak menerima datagram tertunda. Uji ini tidak menidurkan perangkat fisik. Tanpa variabel lingkungan, fixture memajukan jam izin secara sintetis. Batas waktu bawaan 30 detik memutus percobaan nyata pertama. Skrip kini memberi kasus ini 60 detik.

Regresi browser berikut juga keluar 0. Semua perintah memakai `node scripts/browser-ipv4.mjs --release` dengan opsi pada tabel.

| Opsi dan hasil | run_id macOS | run_id Linux |
| --- | --- | --- |
| Tanpa opsi tambahan, 38 skenario IPv4 | 7190290e-31b9-4d9b-bda5-daeaea854b91 | 22e90930-af8d-4155-b10d-b95085333717 |
| `--migration`, dua arah pada loopback | 57e91be9-32e2-40a4-a406-e4db299650cb | 8a099792-34aa-4027-a45b-3b8ec06c1cea |
| `--dual`, empat jalur pada loopback dan LAN | 2261668b-6e50-4186-94c6-80b46217fed5 | Blocked karena antarmuka kontainer tidak memiliki IPv6 LAN |

### AC-5. Pencatatan dan persiapan Windows

[Catatan JSON](../../../scripts/platform-evidence.mjs) pada akhir `--platform` berlaku untuk siklus browser itu saja. Gunakan `STREAMLY_CPU` bila CPU tamu tidak dikenali dan `STREAMLY_REVISION` untuk salinan di luar Git. Simpan keluaran dengan run_id yang sama. Ringkasan di atas menjadi bukti tersimpan. Kegagalan sebelum catatan sukses perlu dicatat terpisah dengan perintah dan galat pertama.

Menurut [panduan Windows Blood 0.0.23](https://github.com/anomalyco/blood/blob/v0.0.23/docs/windows-bootstrap.md), target Windows masih eksperimental. Siapkan Windows 10 atau 11 x64, Clang 16 atau lebih baru, lld-link, MSVC C++ Build Tools dan Windows SDK. Gunakan [rilis Blood 0.0.23](https://github.com/anomalyco/blood/releases/tag/v0.0.23) untuk x86-64 Windows. Jalankan pemeriksaan di terminal pengembang x64.

```powershell
blood --version
clang --version
Get-Command lld-link, cl, node, powershell.exe
blood check
node --test scripts/platform-evidence.test.mjs
```

Verifikasi tautan [Ffi.windows](../../../package.blood) dengan dependensi MSVC x64 termasuk zlib, dan sediakan metadata versi di `.rtc-deps/lib/pkgconfig`. Fixture shell memakai API POSIX dan perlu adaptasi native. Siapkan Node.js 26, Playwright 1.66.1 di `.blood/rtc-tools`, Chromium di subdirektori `browsers` serta `ffmpeg.exe` dengan libopus dan libx264. Sesudah itu jalankan dari akar proyek.

```powershell
blood test
node scripts/browser-ipv4.mjs --platform --release
node scripts/browser-ipv4.mjs --migration --release
node scripts/browser-ipv4.mjs --dual --release
```

Harness menyediakan penghitung `HandleCount` melalui PowerShell. Jalur ini belum dijalankan. Uji Windows tetap memerlukan bukti kedua peran dan tiga profil, kondisi `WSAEWOULDBLOCK` dan `WSAENOBUFS`, pelepasan pegangan, izin setelah tidur, serta hasil siklus browser. Pengujian WSL tidak memenuhi bukti Windows.

## AC-3 dan AC-5. IPv6 pada bridge virtual Linux

Pengujian lanjutan memakai sumber Git `88fed0772b2970f1164ba0292f10d01cdc5df076` pada Apple M4 Pro melalui Kiri 0.3.4. Kontainer `node:26.10.0-bookworm-slim` menjalankan Debian 12.15 aarch64, kernel 6.18.58, Blood 0.0.23 (`2104e071`), Clang 19.1.7, Node.js 26.10.0, Playwright 1.66.1 dan Chromium Debian 156.0.8078.159. Penyedia lokal dari `JOBS=8 sh scripts/prepare-rtc.sh` memakai OpenSSL 3.5.10 dan libSRTP 2.8.3.

Untuk mengulang, siapkan kontainer uji dengan dependensi seperti pada pengujian Linux awal. Buat bridge dengan `docker network create --driver bridge --internal --ipv6 --subnet "$ULA" "$NET"` memakai prefiks ULA /64 yang tidak tumpang tindih. Lepaskan hanya kontainer uji dari jaringan bawaan dengan `docker network disconnect bridge "$CONTAINER"`, lalu hubungkan lewat `docker network connect "$NET" "$CONTAINER"`. Periksa alamat dengan `ip -br addr` dan jalankan `node scripts/browser-ipv4.mjs --dual --release` di akar paket dalam kontainer.

Saat pengujian, satu-satunya jaringan Docker adalah bridge internal. Antarmuka eth0 memiliki IPv4 privat, IPv6 ULA dengan scopeid 0 dan IPv6 link-local. Pengirim dan Chromium berbagi namespace jaringan. Perintah `ip -6 route get` untuk ULA milik eth0 menunjukkan rute lokal melalui lo. Label LAN pada [harness](../../../scripts/browser-ipv4.mjs) mengacu pada alamat antarmuka virtual. Hasil ini tidak membuktikan transit paket melintasi bridge, komunikasi antarhost atau LAN fisik.

Hasil lokal `run_id a4dea81a-57df-4880-9144-5f4de743185c` selesai dengan kode 0. Keempat skenario lulus, yaitu `loopback/IPv4/input`, `loopback/IPv6/input`, `LAN/IPv4/input` dan `LAN/IPv6/input`. Harness memeriksa dua kandidat host satu port, menyingkirkan kandidat alternatif sebelum ICE dan mencocokkan alamat serta port tujuan. Setiap sesi menghasilkan `pixels=AB decoded=2 reverse=true`, satu input beserta balasan dan `CLOSED 2 1`. Pengikatan ulang port berhasil lewat UDP4 saat proses masih hidup. Audio dan pengikatan ulang UDP6 tidak diuji oleh mode ini.

Di kontainer yang sama, `blood check` dan `BLOOD_NO_VERDICT_CACHE=1 blood test` lulus (139/139). Kontainer serta bridge sementara sudah dihapus dan Kiri dibiarkan aktif. Bukti ini melengkapi hasil Linux terdahulu untuk alamat IPv6 non-loopback. Tahap pengembangan masih menunggu verifikasi Windows.

## Verifikasi macOS pada 09f7917

Cakupan pemeriksaan ini terbatas pada pengirim macOS. Pada revisi bersih `09f7917d5f76016a23d2dbf95f38b27adba5f406`, perintah `node scripts/browser-ipv4.mjs --platform --release` keluar 0 dengan run_id `ba00b2a4-b6d6-4b4e-922b-b2c216f48c3b`. Catatan ini menggantikan penanda revisi kerja pada pengujian siklus macOS setelah port.

| Kriteria | Bukti pada macOS |
| --- | --- |
| AC-1 | Empat sesi media melalui loopback IPv4 mendekode gambar AB, membalas satu input dan menerima 50 paket Opus per sesi. Puncak nada 1007,8125 Hz teramati pada 34, 37, 37 dan 37 sampel. Saat sesi aktif, batas berubah dari 4.000.000 ke 900.000 bit/detik. Statistik dan laporan audio serta video diperiksa. |
| AC-2 | Sesi media memakai kedua peran DTLS. [Regresi setelah port](windows-cross.md#regresi-sesudah-port) dan fixture video mencakup H.264, H.265 Main dan Main10 dengan peer terkontrol. Hasil ini tidak menyatakan Chromium menerima ketiga profil. |
| AC-3 | Sumber paket, native dan skrip sama dengan `88fed07`. Bukti sebelumnya tetap berlaku untuk 38 skenario IPv4, dua migrasi, empat jalur dual pada satu host, filter Tailscale sintetis, fallback IPv4 dan penangguhan penjadwal 31 detik. Perangkat tidak ditidurkan secara fisik. |
| AC-4 | Enam siklus dalam satu proses mengembalikan deskriptor dari tiga ke tiga dan mengizinkan pengikatan ulang UDP4. Sesi baru berhasil setelah penutupan dari callback dan setelah kegagalan identitas peer. |
| AC-5 | macOS 27.3.1 (26C91), Darwin 27.3.0, Apple M4 Pro arm64, Blood 0.0.23 (`d1b78d0b`), OpenSSL 3.5.10, libSRTP 2.8.3 dan Chromium 161.0.8219.4. IPv6 tersedia. Catatan runtime untuk enam siklus memuat revisi bersih dan tidak mencatat kegagalan. |

Pemeriksaan ini tidak menambah bukti Linux atau Windows. Build MSVC dan eksekusi di Windows masih tertunda. Semua persyaratan lintas sistem tetap terbuka.
