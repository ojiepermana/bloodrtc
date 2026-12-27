# 0016. Pesan teks dan biner

**Date**: 2026-12-26

**Status**: In Progress

[Indeks spesifikasi](index.md) · [Scope 0016](../scope/0016-pesan-teks-dan-biner.md) · Beta

## Summary

Teks dan biner menggunakan operasi terpisah. Penerima aplikasi memperoleh byte satu pesan utuh, termasuk ketika isi kosong. Ukuran kiriman dibatasi oleh kemampuan kedua pihak.

## Context

Browser memerlukan jenis muatan untuk membedakan teks, biner dan pesan kosong. Satu pesan yang sah juga bisa melebihi ruang antrean yang sedang tersedia.

## Requirements

Sebagai aplikasi, saya ingin membedakan pesan yang perlu diperkecil, pesan yang dapat dicoba kemudian, dan pesan yang sudah diterima antrean.

* **AC-1** Teks UTF-8 dan biner, termasuk byte nol dan kedua jenis kosong, sampai dengan jenis yang benar di browser. Callback aplikasi menyerahkan isi utuh sekali.
* **AC-2** Pengiriman menghormati batas efektif dari SDP. Batas penerimaan lokal tetap 262.144 byte.
* **AC-3** Pesan besar yang sah dapat dipecah dan dirakit tanpa mencampur isi atau kehilangan urutan per aliran.
* **AC-4** `TooLarge`, `NotReady` dan `QueueFull` dapat dibedakan tanpa perubahan isi antrean ketika gagal.

## Options considered

* **Menitipkan buffer aplikasi sampai konfirmasi** mengurangi salinan, tetapi memperpanjang masa pinjaman melewati penutupan dan percobaan ulang.
* **Menyalin saat penerimaan** menggunakan ruang terbatas tambahan. Aplikasi bebas memakai ulang masukan segera setelah panggilan selesai.

## Decision

Gunakan antrean pesan milik sesi seperti `sctp_enqueue_user`. Pertahankan satu deskripsi per pesan dan format kosong sesuai RFC 8831.

## Rationale

Satu deskripsi mengikat aliran, jenis dan panjang sebelum fragmentasi. Dengan begitu perubahan kanal tidak memindahkan balasan yang sudah diterima.

## Feature design

### API dan batas

| Operasi | Masukan dan keluaran | Identitas muatan SCTP (PPID) |
|---|---|---|
| `send_text(text: str)` | Pinjam teks UTF-8, panjang dalam byte. Hasil `()` saat salinan masuk | 51 untuk teks berisi data, 56 untuk kosong |
| `send_binary(data: [u8])` | Pinjam byte apa adanya. Hasil `()` saat salinan masuk | 53 untuk biner berisi data, 57 untuk kosong |
| `Message(data: [u8])` | Pinjaman dalam callback, panjang dari hasil rakitan. Bila perlu, aplikasi menyalin sebelum kembali | Hanya byte. PPID dan ID aliran tetap internal. Pesan kosong menghasilkan panjang nol |

Jawaban mengumumkan `max-message-size:262144`. Jika atribut peer hilang, batas keluar 65.536 byte. Nol berarti peer tidak memberi batas tambahan. Untuk angka positif ambil nilai terkecil dari atribut dan 262.144. Tolak atribut negatif, berformat selain desimal atau melampaui rentang `u64` saat penguraian. Batas keluar yang diperbarui berlaku menurut 0021. Batas lokal masuk berlaku terpisah.

Pada sesi hidup, cek ukuran lebih dulu, lalu `Connected` dan kanal balasan 0015, lalu ruang antrean. Ukuran berlebih memberi `TooLarge` bahkan ketika kanal belum siap. `NotReady` berarti belum bisa membalas. `QueueFull` berarti salah satu dari 32 deskripsi atau 524.288 byte isi tidak muat. Sesi yang sedang tutup memberi `Closed`. Konfirmasi peer berlangsung sesudah pengantrean. Pengulangan operasi sukses membuat pesan baru.

### Fragmentasi dan penerimaan

1. Simpan ID aliran terpilih, PPID, panjang dan isi secara atomik. Pesan kosong memakai satu deskripsi dan nol byte isi. Jangan mengubah posisi baca ketika slot fragmen belum cukup.
2. Butuhkan `ceil(max(1, panjang) / 1024)` slot dari 512 slot kirim. Gunakan satu nomor pesan per aliran dan nomor transmisi berbeda per fragmen. Tandai awal dan akhir, termasuk keduanya untuk satu fragmen. Pesan kosong membawa satu byte nol pengisi dan PPID kosong.
3. Pada kanal sah, rakit satu rangkaian fragmen dalam satu asosiasi menurut 0017. Periksa aliran, nomor pesan, PPID, urutan awal serta akhir, dan kapasitas sebelum menambah isi. Buang rakitan rusak atau terlalu besar tanpa callback parsial. Muatan kosong menghapus byte pengisi. Kontrol DCEP tidak menjadi pesan pengguna.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Panggil kedua API publik dengan `é`, biner `00 ff 00` dan kedua jenis pesan kosong. Balikkan pesan yang sama dari browser. | Browser mendapat teks dua byte UTF-8, tiga byte biner, string kosong dan biner kosong. Callback lokal melaporkan panjang 2, 3, 0, 0. |
| AC-2, AC-4 | Uji atribut absen, 1.024, 0 dan 300.000. Kirim tepat pada batas dan satu byte lebih. | Batasnya 65.536, 1.024, 262.144 dan 262.144. Satu byte lebih selalu `TooLarge`. |
| AC-3 | Kirim 81.920 byte diikuti penanda pada peer dengan batas cukup, lalu ubah buffer asli segera. | Pesan pertama memakai 80 fragmen dan tetap identik dengan sumber awal. Penanda tiba sesudahnya. |
| AC-2, AC-4 | Tahan konsumen, antrekan 32 pesan kosong atau dua pesan 256 KiB. Uji juga rakitan masuk 262.145 byte. | Pesan baru berisi satu byte gagal `QueueFull` pada kedua antrean. Tidak ada callback dari rakitan berlebih. |

## Build plan

1. Uji kedua operasi publik hingga browser, termasuk pesan kosong dan batas tepat. (AC-1, AC-2)
2. Terapkan reservasi fragmen dan periksa isi serta urutan setelah perakitan. (AC-3)
3. Pisahkan kegagalan kesiapan, kapasitas deskripsi, kapasitas byte dan rakitan cacat. (AC-2, AC-4)

## Consequences

Jalur publik tetap sederhana, dengan biaya salinan serta hilangnya jenis dan asal kanal pada callback. **Tambahan bukti terhadap C** mencakup panggilan publik biner dan kosong. Tes fungsi SCTP internal saja belum memeriksa jalur tersebut.

## References

[Plan 4](../plan/04-datachannel.md) · [API pesan](../../tailrtc/include/tailrtc.h#L142) · [send_datachannel_impl](../../tailrtc/src/tailrtc_send.c#L258) · [sctp_enqueue_user](../../tailrtc/src/sctp.c#L500) · [sctp_drain_user_queue](../../tailrtc/src/sctp_data.c#L204) · [Batas peer](../../tailrtc/tests/test_sctp.c#L409) · [Pesan 80 KiB](../../tailrtc/tests/test_sctp.c#L561)

[RFC 8831](https://datatracker.ietf.org/doc/html/rfc8831) · [RFC 8841](https://datatracker.ietf.org/doc/html/rfc8841)

Terkait dengan [0015 · Pembukaan dan pemilihan kanal](0015-pembukaan-dan-pemilihan-kanal.md) · [0017 · Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0022 · Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md).
