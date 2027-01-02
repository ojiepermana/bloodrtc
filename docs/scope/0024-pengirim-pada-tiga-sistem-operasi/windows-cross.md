# Port pengirim Windows x64

**Develop masih terblokir.** Pada revisi kerja setelah `df96d5d`, macOS menghasilkan dua EXE Windows. Keduanya belum dijalankan. [Matriks pengujian](development-report.md) masih memerlukan hasil dari pengirim pada Windows.

## Perubahan native

[Transport](../../../native/transport.c) mengelola masa hidup Winsock per transport, memakai SOCKET berukuran penuh dan menunggu peristiwa jaringan serta sinyal produsen. [WSAEventSelect](https://learn.microsoft.com/en-us/windows/win32/api/winsock2/nf-winsock2-wsaeventselect) dipasangkan dengan WSAEnumNetworkEvents. QueryPerformanceCounter mengukur waktu media, [QueryInterruptTime](https://learn.microsoft.com/en-us/windows/win32/api/realtimeapiset/nf-realtimeapiset-queryinterrupttime) mengukur waktu izin termasuk tidur, dan FILETIME memasok waktu NTP. [Kunci bersama](../../../native/platform.h) menggunakan SRWLOCK pada Windows dan pthread pada macOS serta Linux untuk transport dan [SCTP](../../../native/sctp.c).

Penanganan reset UDP mengacu pada [TailRTC karya Lewis Orton](../../../tailrtc/src/tailrtc.c), revisi `1ee59df1`, [AGPL-3.0](../../../LICENSE). Salinan acuan tetap utuh dan berada di luar daftar sumber [FFI](../../../package.blood).

## Reproduksi dari macOS

Gunakan Blood 0.0.23, Perl, Make, CMake 4.5.1 dan [LLVM-MinGW UCRT](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215) dengan Clang 23.1.8. SHA-256 arsip `llvm-mingw-20261215-ucrt-macos-universal.tar.xz` yang digunakan adalah `b4351e7d29b9b0a706802a29e9006b0c617e06608d8d781d521d463c783bf46c`. Ekstrak ke direktori sementara. Kumpulkan arsip OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0 dari `.rtc-deps/src` serta [zlib-1.4.tar.gz](https://github.com/madler/zlib/releases/tag/v1.4) dalam satu direktori. [Skrip lokal](../../../scripts/windows-cross.sh) memeriksa empat hash, membangun pustaka statis dan menyalin paket ke direktori kerja baru di TMPDIR.

```sh
LLVM_MINGW="$work/llvm" STREAMLY_ARCHIVES="$work" TMPDIR="$work" JOBS=8 \
  PATH="$PWD/.rtc-deps/tools/venv/bin:$PATH" sh scripts/windows-cross.sh
```

Perintah selesai dengan kode 0. Blood menghasilkan 50 bagian IR untuk target x86_64-pc-windows-msvc. Clang membentuk ulang objek x86-64-v3 untuk GNU UCRT, mengompilasi C dengan `-Wall -Wextra -Werror` dan menautkan kedua program. llvm-readobj menunjukkan PE32+ AMD64 dan impor WSAEventSelect dari WS2_32.dll. SHA-256 berikut mengidentifikasi hasil satu percobaan.

| Berkas | SHA-256 |
| --- | --- |
| probe.exe | `7ac97b961045c1db589aca713f4fdd1330b8ca265001f7104741b20b04f5819f` |
| transport_test.exe | `8a0dc44f0f786e137d382bc18f49b5cbbedcfe825b33b442667c48f3c009df3d` |

## Verifikasi yang tersisa

Build langsung `blood build --release --target x86_64-pc-windows-msvc streamlyrtc.probe.main` pada macOS berhenti dengan kode 1 karena Windows SDK tidak tersedia (`winsock2.h`). Tautan objek MSVC langsung dengan driver GNU juga gagal menyelesaikan `__chkstk` dan `_fltused`. Jalur IR di atas memeriksa kompilasi dan tautan GNU. Daftar pustaka MSVC masih perlu diuji secara terpisah.

Pada mesin Windows x64 dengan dukungan x86-64-v3, jalankan `.\transport_test.exe` dari keluaran skrip. [Uji transport](../../../scripts/transport_test.c) memeriksa penanganan WSAEWOULDBLOCK, WSAENOBUFS dan WSAEINTR, bangun, UDP lokal, penutupan callback dan jumlah handle setelah pemanasan serta delapan siklus. Simpan keluaran dan kode keluar.

Untuk memeriksa build native, ikuti [persiapan Windows](development-report.md#AC-5-pencatatan-dan-persiapan-windows). Gunakan pustaka statis x64 yang kompatibel dengan CRT MSVC /MD di `.rtc-deps/lib` dengan nama usrsctp.lib, srtp2.lib, libssl.lib, libcrypto.lib dan libzs.lib, header di `.rtc-deps/include`, serta metadata versi openssl.pc dan libsrtp2.pc di `.rtc-deps/lib/pkgconfig`. Jalankan build langsung dari terminal pengembang x64, lalu rangkaian Blood dan browser termasuk IPv4, kedua peran, tiga profil, migrasi, dual-stack, izin setelah tidur dan pelepasan sumber daya. Fixture shell POSIX masih memerlukan adaptasi untuk Windows.

## Regresi sesudah port

macOS dengan Chromium 161.0.8219.4 dan Linux Kiri dengan Chromium 156.0.8078.159 lulus `blood check`, `BLOOD_NO_VERDICT_CACHE=1 blood test` (139), `sh scripts/session-test.sh` (15), `STREAMLY_REAL_SUSPEND=1 sh scripts/video-test.sh --main10` (26, Y=513), lima kasus transport C dan satu uji validator bukti. Kedua platform mengamati puncak 1007,8125 Hz untuk nada 1 kHz pada empat sesi. Perintah browser memakai `node scripts/browser-ipv4.mjs --release` dengan opsi pada tabel.

| Opsi dan hasil | run_id macOS | run_id Linux |
| --- | --- | --- |
| `--platform`, 6 lulus | 818634c6-55b7-4ce1-92cb-12024dfdaa10 | 19031831-362f-4575-a086-21abff13e3d2 |
| `--migration`, 2 lulus | 131b8961-3fb1-43fd-9076-11eb72eddc98 | f0eccf47-7bd3-4565-8a8e-f5ebdf069fc4 |
| `--dual`, 4 lulus pada macOS | 0194de28-45ce-4ee5-8db1-29851030b237 | IPv6 LAN tidak tersedia pada tamu |
| IPv4, percobaan pertama | a90e3923-de9b-4dbb-9fac-3625635a10fb (38 lulus) | d8cda534-fb90-432f-bfd6-ba3d5b8725d2 (31 lulus, lalu kode 1) |

Pada Linux, `LAN/video` melaporkan `missing frames`. Pengirim mencatat A dan B. Chromium mendekode dua frame, tetapi pengambilan sampel kanvas hanya mencatat B. Penyebab belum terkonfirmasi.

Pengulangan penuh tanpa perubahan kode atau ambang pada Linux (`cf36a511-da49-427c-8593-95a7dd36ec23`) selesai dengan kode 0. Seluruh 38 skenario lulus, termasuk `LAN/video` dengan `pixels=AB decoded=2`.
