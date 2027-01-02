# 0030. Kanal input dibuka oleh Viewer

Beta · [Scope](../scope/0030-kanal-input-dibuka-oleh-viewer.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Summary

Viewer Blood meminta satu kanal input setelah terhubung. Host menerapkan satu pilihan di aplikasi contoh dan mengembalikan nomornya pada sesi yang sama.

## Context

0029 menyediakan satu pemilik I/O dan identitas peer tervalidasi. Connected belum menjamin SCTP siap. Event Message tidak memuat nomor aliran.

## Requirements

* AC-1. Permintaan eksplisit setelah Connected menunggu SCTP dan mengirim satu DCEP OPEN reliable ordered berlabel input. Pilih SID genap untuk klien DTLS dan ganjil untuk server dalam batas aliran. Hanya ACK lengkap PPID 50 berisi byte 2 pada SID itu sesudah OPEN diterima antrean menghasilkan satu ChannelOpened.
* AC-2. Tolak pembukaan ganda dan pengiriman sebelum siap. Abaikan OPEN peer pada Receiver, ACK dini, salah dan berulang, serta data dini atau dari aliran lain. Uji batas 262144 byte dan satu byte lebih. Pertahankan batas antrean. Host menolak label lain dan kanal tambahan sebelum menerapkan pilihan. Uji penolakan itu.
* AC-3. Reset, akhir asosiasi dan penutupan membuang niat dan pesan tertunda. ACK lama tidak mengaktifkan kembali kanal. Uji tutup saat menunggu dan sesudah antre, pelepasan port dan sesi berikutnya.
* AC-4. Dua program Blood pada loopback IPv4 macOS bertukar SDP lokal tepercaya tanpa Python, memeriksa pilihan dan balasan melalui RTC. Tolak format keliru dan nomor balasan berbeda.
* AC-5. Pengirim lama tetap lulus pengujian paket, sesi, Host dan Chromium di macOS.

## Decision

Tambahkan operasi buka dan kirim biner pada Receiver. Pakai kembali poll sesi, antrean dan pengangkutan SCTP yang ada. Pisahkan status pembukaan lokal dari daftar pembukaan oleh peer. Pertahankan mode Host untuk Chromium.

## Feature design

| Nilai | Asal |
|---|---|
| SID | Peran DTLS sesi, 0 untuk klien dan 1 untuk server |
| Pilihan | Viewer mengirim tiga byte versi 1, jenis 1, nomor 1 sampai 255 (uji 17 dan 42) |
| Balasan | Host membaca pilihan, memperbarui nilai lokal lalu mengirim versi 1, jenis 2 dan nomor yang diterapkan |
| Identitas jawaban | Host mengembalikan tawaran asli beserta jawaban melalui jalur lokal tepercaya 0029 |

Uji transisi dan data salah secara deterministik (AC-1 sampai AC-3), lalu cocokkan nomor pada dua proses dan jalankan regresi pengirim (AC-4 dan AC-5).

## Options considered

Pembukaan otomatis mengubah sesi yang hanya menguji transport. Kanal umum berganda memerlukan cara membedakan asal pesan.

## Rationale

Satu permintaan eksplisit menjaga jalur 0029 dan membuat tiap pesan dapat dikaitkan dengan satu kanal. Versi format aplikasi terpisah dari versi RTC.

## Build plan

1. Tambahkan status dan API Receiver serta uji aliran, antrean dan penutupan (AC-1 sampai AC-3).
2. Daftarkan apps/desktop/viewer di workspace.blood, perluas Host dengan API publik streamlyrtc saja seperti Viewer, uji kontrak aplikasi dan jalankan keduanya dari tests/e2e dua kali dengan tenggat (AC-3 dan AC-4).
3. Jalankan blood check, blood test, receiver-test, session-test, package-test serta browser-ipv4 untuk Host dan pengirim (AC-5).

## Consequences

Satu pembukaan per sesi. Setelah reset, buat sesi baru. Tidak ada migrasi data. Balikkan commit 0030 untuk kembali ke 0029 dan ulangi regresi pengirim. Perakitan video menunggu 0031.

* [x] Accepted setelah verifikasi macOS
