# 0015. Pembukaan dan pemilihan kanal

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0015](../scope/0015-pembukaan-dan-pemilihan-kanal.md) · Beta

## Summary

Setelah DTLS siap, satu asosiasi SCTP dapat membawa beberapa kanal. Browser memberi label saat membuka kanal. Pengirim memilih satu kanal balasan dan mendahulukan `input`.

## Context

Sesi dapat mengirim gambar ketika asosiasi pesan belum terbentuk. Bahkan sesudah pembukaan kanal `mouse`, aplikasi belum tentu mempunyai jalur untuk membalas.

## Requirements

Sebagai pengembang desktop, saya ingin mengenali label kanal baru dan membalas melalui kanal yang tepat tanpa mengelola ID aliran SCTP.

* **AC-1** Satu bagian aplikasi yang diterima sejak awal dapat membuka asosiasi pada kedua peran DTLS. Kehilangan satu pesan pembentukan dapat dipulihkan.
* **AC-2** OPEN sah memicu konfirmasi dan pemberitahuan label sekali. Paket dengan asal, integritas atau panjang salah tidak membuka kanal.
* **AC-3** Kanal pertama selain `mouse` dipilih untuk balasan. `input` mengambil prioritas. `mouse` sendiri tetap dapat mengirim pesan masuk.
* **AC-4** SHUTDOWN atau ABORT sah mengakhiri kesiapan data tanpa mengubah status media yang masih sehat.

## Options considered

* **Memakai kanal pertama apa pun** memerlukan sedikit keadaan, tetapi dapat mengarahkan balasan andal ke kanal gerakan mouse.
* **Memilih berdasarkan label** sesuai `sctp_dispatch_message` membatasi kendali aplikasi tetapi mempertahankan perilaku publik acuan.

## Decision

Kelola satu asosiasi dan pemetaan ID aliran ke label di dalam sesi. Simpan `selected: Option<u16>` sebagai tujuan kiriman baru. Jangan sediakan operasi publik untuk memilih aliran.

## Rationale

Pemilihan sekali saat pesan diterima antrean menjaga isi balasan lama pada kanal yang diharapkan, meskipun browser membuka `input` sesudahnya.

## Feature design

### Pembentukan dan pemeriksaan

| Tahap | Sumber masukan | Keadaan atau hasil |
|---|---|---|
| `answer` | `UDP/DTLS/SCTP webrtc-datachannel` dan `sctp-port` positif sampai 65.535, bawaan acuan 5.000 | Satu asosiasi opsional. Gunakan port SCTP yang ditawarkan untuk kedua sisi seperti C. Port UDP tetap milik sesi |
| `Connected` | Peran DTLS 0005 | Klien mengirim INIT menuju `CookieWait`, menerima INIT_ACK dan mengirim COOKIE_ECHO menuju `CookieEchoed`. COOKIE_ACK sah menghasilkan `Established` |
| Sisi server | INIT sah dalam `Listen` | Balas INIT_ACK dengan cookie terautentikasi yang terikat sesi. COOKIE_ECHO sah menghasilkan COOKIE_ACK dan `Established` |
| `stats()` | Status asosiasi dan pemilihan aliran | `sctp_connected` hanya pada `Established`. `datachannel_open` memerlukan asosiasi itu dan tujuan terpilih |
| SHUTDOWN atau ABORT sah | Pemeriksaan tag asosiasi, termasuk tag pantulan ABORT | Balas SHUTDOWN sesuai protokol, matikan timer dan lepaskan antrean serta semua pilihan kanal. Kedua status menjadi salah |

Hanya data DTLS dari peer aktif boleh masuk. Periksa port SCTP, CRC-32C, panjang dan batas tiap bagian beserta padding, tag verifikasi sesuai tahap dan umur cookie maksimal 60.000 ms. Cookie dari masa depan, sesi lain atau yang tidak sah tidak mengaktifkan asosiasi. Untuk INIT dan COOKIE_ECHO yang belum dijawab, timer T1 mulai 200 ms lalu berlipat hingga 1.000 ms. Hentikan pada konfirmasi tahap terkait, pembatalan atau tutup sesi. Pertukaran ulang tidak menggandakan asosiasi.

### Pembukaan DCEP

Terima OPEN pada PPID 50, tipe 3, panjang dasar 12 byte, panjang label dan protokol 16 bit sesuai sisa muatan. Validasi UTF-8, arah aliran sesuai peran DTLS dan ID dalam batas kedua sisi, maksimum lokal 64 aliran. Simpan jenis kanal dan parameter keandalan per ID. Kanal andal terurut (`0x00`) atau tanpa urutan (`0x80`) menggunakan parameter nol. Untuk jenis dengan batas pengiriman ulang (`0x01` atau `0x81`) dan umur dalam milidetik (`0x02` atau `0x82`), simpan parameter `u32` dari OPEN. Bit tinggi menandai pilihan tanpa urutan pada jalur masuk. Gunakan penanda DATA dan `FORWARD-TSN` yang disepakati untuk memproses pesan masuk. Tolak jenis tak dikenal tanpa ACK atau publikasi. Pengiriman publik selalu andal dan terurut sesuai 0017. Aplikasi tidak dapat mengubah umur maupun batas percobaan per kiriman.

Label dibandingkan utuh dan peka terhadap huruf besar kecil. Antrekan ACK tipe 2 pada aliran sama sebelum `ChannelOpened(label: str)`. Bila belum ada ruang, tahan satu pembukaan per aliran dan coba pada putaran berikut. Penerima callback meminjam label selama panggilan.

* `mouse` dan `input` mendapat konfirmasi data segera menurut 0017. `mouse` tidak mengubah tujuan. OPEN pertama selain `mouse` mengisi tujuan kosong. OPEN `input` baru selalu mengambil alih untuk pesan selanjutnya. Kanal lain tidak menggantikan tujuan yang sudah ada.
* OPEN ulang untuk aliran yang sama tidak memicu callback kedua. Abaikan konflik label serta ACK tanpa pembukaan lokal. `Message(bytes)` hanya untuk kanal terbuka. Label tidak memberikan hak akses desktop.
* Jika transport melaporkan penutupan aliran yang sah, hapus status aliran itu, termasuk pilihan balasan bila terkait. Tunggu OPEN baru sebelum memilih kembali bila tujuan hilang. Jangan arahkan pesan lama ke kanal lain atau ke pemakaian ulang ID yang sama. Bedakan generasi ID saat menerima OPEN baru. Operasi pengaturan ulang aliran oleh aplikasi berada di luar scope.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Hilangkan INIT_ACK lalu COOKIE_ACK sekali pada dua peran. | Pengulangan T1 memulihkan pertukaran. Status SCTP berubah sekali dan status kanal masih salah. |
| AC-2 | Uji cookie 60.001 ms, CRC salah, tag asing dan OPEN dengan panjang palsu. | Tidak ada asosiasi atau kanal baru, callback dan tujuan tetap. |
| AC-2, AC-3 | Buka `mouse`, `control`, `input` dan `chat`. Ulangi dengan `input` pertama. | Pesan `mouse` dapat masuk. Balasan sebelum `control` pada urutan pertama gagal `NotReady`. Sesudah `input` semua balasan baru menuju `input`. |
| AC-4 | Saat video berjalan kirim ABORT dengan tag salah lalu benar. Ulangi dengan SHUTDOWN. | Hanya pesan sah menutup data. Peer tetap menerima video, dan kiriman data baru ditolak. |
| AC-2, AC-3 | Buka `input` andal dan `mouse` tanpa urutan dengan batas ulang nol. Sisipkan OPEN berjenis tak dikenal. | Dua kanal sah dikonfirmasi, hanya `input` dipilih. OPEN lain tidak mengubah keadaan. |
| AC-3, AC-4 | Saat aliran terpilih ditutup, coba kirim lalu buka kembali ID itu dengan OPEN baru. | Balasan sementara gagal `NotReady`. OPEN baru memicu satu pemberitahuan. Pesan lama tidak berpindah ke generasi baru. |

## Build plan

1. Bangun satu asosiasi dari penawaran awal dan pulihkan kehilangan pembentukan. (AC-1)
2. Kaitkan OPEN dan ACK dengan callback serta pilihan balasan di kedua urutan. (AC-2, AC-3)
3. Uji masukan cacat dan penghentian asosiasi ketika media terus berjalan. (AC-2, AC-4)

## Consequences

**Perbedaan dari C** berupa label utuh, pemeriksaan aliran dan penundaan publikasi sampai ACK mendapat ruang. C menyalin hingga 127 byte label dan dapat mengabaikan hasil pengantrean ACK. Blood perlu menyimpan status pembukaan tertunda agar tidak melaporkan kanal yang belum dapat dikonfirmasi.

## References

[Plan 4](../plan/04-datachannel.md) · [Pembuatan asosiasi](../../tailrtc/src/tailrtc.c#L592) · [Pembentukan SCTP](../../tailrtc/src/sctp.c#L222) · [sctp_dispatch_message](../../tailrtc/src/sctp_data.c#L265) · [Callback publik](../../tailrtc/src/tailrtc_transport.c#L210) · [Cookie](../../tailrtc/tests/test_sctp.c#L59) · [Urutan pembukaan](../../tailrtc/tests/sctp/partial_reliability.c#L74)

[RFC 8261](https://datatracker.ietf.org/doc/html/rfc8261) · [RFC 8831](https://datatracker.ietf.org/doc/html/rfc8831) · [RFC 8832](https://datatracker.ietf.org/doc/html/rfc8832) · [RFC 9260](https://datatracker.ietf.org/doc/html/rfc9260)

Terkait dengan [0002 · Video dan input dalam satu sesi IPv4](0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0016 · Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [0017 · Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
