# 0022. Pengiriman serentak saat jaringan sibuk

**Date**: 2026-12-26

**Status**: Accepted

[Indeks spesifikasi](index.md) · [Scope 0022](../scope/0022-pengiriman-serentak-saat-jaringan-sibuk.md) · Beta

## Summary

Aplikasi dapat memasok tiga jenis data sambil membaca statistik dan mengubah batas laju. Ketika soket sibuk, setiap jalur mempertahankan aturan pemulihannya sendiri dan sesi tetap dapat ditutup.

## Context

Satu antrean video penuh dapat bertepatan dengan suara baru, input dan tenggat persetujuan. Pemeriksaan terpisah per jenis data tidak memperlihatkan siapa yang memperoleh kesempatan ketika semua aktif.

## Requirements

Sebagai pengembang desktop, saya ingin melanjutkan input dan suara ketika video perlu menunggu serta tetap dapat menghentikan sesi yang sibuk.

* **AC-1** Pengiriman video, audio, teks dan biner, perubahan batas serta pembacaan statistik dapat tumpang tindih tanpa merusak data atau menghasilkan konfigurasi campuran.
* **AC-2** Saat pacer video menahan kiriman, audio tetap mendapat kesempatan dan SCTP dapat maju sesuai jendelanya.
* **AC-3** Setelah soket kembali siap, video melanjutkan slot sah atau memulihkan gambar, audio baru dilayani dan pesan yang tertahan diterima utuh sekali.
* **AC-4** Penutupan dan kedaluwarsa persetujuan menghentikan aktivitas meskipun ada lalu lintas masuk terus menerus dan ketiga antrean penuh.

## Options considered

* **Satu antrean FIFO global** memberi urutan mutlak, tetapi membiarkan gambar besar menghalangi suara dan konfirmasi.
* **Antrean per jalur dan satu pemilik transport** mempertahankan aturan yang berbeda dengan kewajiban memberi kesempatan tiap jalur.

## Decision

Terapkan satu urutan perubahan untuk keadaan transport seperti `io_thread_main`. Izinkan produsen menerbitkan data lengkap ke antrean terpisah. Batasi pekerjaan tiap putaran agar timer dan penutupan tetap dilayani.

## Rationale

Urusan bersama mencakup alamat tujuan, proteksi, jam dan penutupan. Menentukan siapa yang mengubahnya menghindari dua percobaan mengeluarkan data tertunda yang sama.

## Feature design

### Kontrak konkurensi

| Operasi | Batas publikasi dan hasil |
|---|---|
| `send_video`, `send_audio`, `send_text`, `send_binary` | Pinjam masukan sampai kembali. Pesan atau frame diterima lengkap atau gagal menurut 0011, 0013 dan 0016. Urutan dalam jalur mengikuti publikasi. Tidak ada urutan bersama antarjalur |
| `set_bitrate_limits` | Hanya pasangan lengkap yang terakhir diterima sebelum pembacaan I/O yang perlu diterapkan. Pembaruan membangunkan pemilik tanpa menunggu paket masuk |
| `stats` | Salinan milik pemanggil menurut 0023. Callback dapat membaca statistik dan mengirim tanpa memegang kunci antrean |
| `renegotiate` dan `close` | Periksa kembali status dan revisi sebelum publikasi. Jika tutup menang hasilnya `Closed`. Jika revisi berubah, validasi ulang arah, batas dan PT sebelum menerima data |

### Satu putaran yang bisa diuji

1. Periksa penghentian dan izin sebelum tindakan keluar. Baca paling banyak 64 datagram per putaran sebagai usulan, lalu beri kesempatan pada timer. Jika masih tersedia, jadwalkan putaran baru tanpa tidur. Setiap respons langsung, termasuk RTX, tetap memeriksa izin dan tujuan saat kirim.
2. Tangani tenggat ICE dan DTLS yang jatuh tempo. Ambil batas antrean audio pada awal gilirannya, paling banyak 64 slot. Coba satu kali per slot, lepas juga bila UDP menolak. Audio yang masuk belakangan menunggu putaran berikutnya.
3. Keluarkan datagram DTLS yang tertahan sebelum menyerahkan fragmen SCTP baru. Penerimaan penuh oleh DTLS dapat menyimpan satu datagram internal. Hasil belum siap tanpa menerima byte mempertahankan posisi SCTP. Layani SACK dan timer lebih dulu lalu kiriman dengan jendela 0017. Ambil batas akhir antrean pada awal giliran SCTP. Batasi satu giliran hingga 64 percobaan serah ke DTLS termasuk kontrol dan pengulangan. Periksa tutup dan persetujuan sebelum tiap percobaan. Jika pekerjaan tersisa sesudah kuota, beri video dan timer giliran sebelum melanjutkan.
4. Terapkan batas laju dan layani sampai 64 paket video per putaran usulan, dengan syarat 0011. Pertahankan byte terlindungi saat soket sibuk. Uji kembali waktu SR lalu tunggu paling lama sampai tenggat terdekat, kesiapan tulis, data masuk atau sinyal produsen. Acuan penantian biasa 15 ms, buffer penuh 2 ms. Jangan berputar tanpa kemajuan.
5. Kegagalan permanen transport, pencabutan persetujuan atau `close` menghentikan produksi dan memicu 0006. Tidak ada pemanggilan kode aplikasi sambil memegang sumber daya yang diperlukan panggilan baliknya.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Jalankan tiga produsen dengan penanda unik, pembaca statistik dan dua pasangan batas berbeda. | Tidak ada byte tercampur atau pasangan setengah berubah. Setiap sukses sesuai satu penerimaan antrean. |
| AC-2, AC-3 | Buat saldo video negatif, kirim Opus dan pesan pendek, lalu gagalkan tulis video serta tahan satu datagram DTLS. | Audio dicoba lebih dulu. Sesudah soket siap, peer menerima pesan sekali dan video pulih dengan nomor dan proteksi konsisten. |
| AC-3 | Penuhi antrean video, audio dan pesan. Pertahankan hambatan lebih dari 150 ms lalu buka. | Pembuangan sesuai jalur, permintaan keyframe dibatasi, audio baru sampai dan isi pesan tetap utuh bila asosiasi bertahan. |
| AC-4 | Pertahankan arus masuk sambil menutup dari callback dan pemanggil lain. Ulangi dengan izin habis. | Pemilik kembali ke pemeriksaan berhenti, tidak menunggu seluruh antrean habis, satu putus dan port bisa diikat ulang. |
| AC-2, AC-4 | Isi ulang antrean SCTP terus menerus dengan jendela terbuka. Jadwalkan satu video, tenggat ICE dan permintaan tutup. | Setiap giliran SCTP terbatas. Video memperoleh kesempatan, pemeriksaan ICE berlangsung dan tutup tidak menunggu antrean kosong. |

## Build plan

1. Jalankan sesi campuran dengan tiga produsen dan ukur urutan pelayanan pada satu putaran. (AC-1, AC-2)
2. Simulasikan saldo habis, buffer penuh dan pemulihan lintas jalur dengan jam terkontrol. (AC-3)
3. Balapkan perubahan konfigurasi dan tutup di bawah arus masuk yang terus tersedia. (AC-1, AC-4)

## Consequences

**Perbedaan dari C** berupa batas kerja per putaran yang eksplisit. Ini dapat meningkatkan jumlah putaran pada beban tinggi. Angka tersebut menjadi nilai awal untuk menguji giliran tiap jalur. Latensi masih perlu diukur. Skenario campuran menambah bukti di luar pengujian berurutan acuan.

## References

[Plan 6](../plan/06-risiko.md) · [Penantian jaringan](../../tailrtc/src/tailrtc_transport.c#L423) · [io_thread_main](../../tailrtc/src/tailrtc_transport.c#L595) · [Antrean audio](../../tailrtc/src/tailrtc_media.c#L408) · [Datagram tertunda](../../tailrtc/src/dtls.c#L760) · [Operasi tertahan](../../tailrtc/tests/test_sctp.c#L241) · [Jalur sesi](../../tailrtc/tests/session/audio.c#L193)

[RFC 8835](https://datatracker.ietf.org/doc/html/rfc8835) · [RFC 8836](https://datatracker.ietf.org/doc/html/rfc8836)

Terkait dengan [0006 · Penutupan dan kegagalan sesi](0006-penutupan-dan-kegagalan-sesi.md) · [0011 · Antrean dan pengaturan laju video](0011-antrean-dan-pengaturan-laju-video.md) · [0013 · Pengiriman Opus](0013-pengiriman-opus.md) · [0016 · Pesan teks dan biner](0016-pesan-teks-dan-biner.md) · [0017 · Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) · [0021 · Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md) · [0023 · Statistik sesi untuk aplikasi](0023-statistik-sesi-untuk-aplikasi.md).
