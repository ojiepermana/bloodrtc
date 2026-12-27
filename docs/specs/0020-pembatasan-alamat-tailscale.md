# 0020. Pembatasan alamat Tailscale

**Date**: 2026-12-26

**Status**: Accepted

[Indeks spesifikasi](index.md) · [Scope 0020](../scope/0020-pembatasan-alamat-tailscale.md) · GA

## Summary

Mode `tailscale_only` membatasi alamat peer untuk seluruh sesi. Aplikasi tetap memilih IP lokal yang akan diumumkan dan bertanggung jawab atas izin pengguna.

## Context

Prefiks alamat dapat diperiksa sebelum memproses datagram. Kesesuaian alamat tidak membuktikan bahwa sebuah perangkat terdaftar di jaringan tertentu. IPv4 juga bisa muncul dalam representasi IPv6.

## Requirements

Sebagai pemilik desktop, saya ingin satu aturan yang sama mencegah pemilihan alamat di luar rentang saat pemeriksaan awal dan saat migrasi.

* **AC-1** Tanpa opsi, LAN dan loopback tetap berfungsi. Dengan opsi, hanya alamat dalam dua rentang yang ditentukan atau bentuk terpetakan yang sesuai dapat menjadi peer.
* **AC-2** Kandidat, pemeriksaan keluar, datagram masuk dan promosi calon menjalankan kebijakan yang sama.
* **AC-3** Alamat yang ditolak tidak menerima balasan, memperbarui izin, memicu callback atau menggantikan tujuan aktif.
* **AC-4** Alamat lokal tetap pilihan aplikasi. Pembatasan alamat tidak meniadakan pemeriksaan identitas dan proteksi.

## Options considered

* **Menyaring hanya kandidat SDP** mengurangi pemeriksaan awal tetapi tidak mencakup peer yang ditemukan melalui datagram masuk.
* **Menegakkan aturan di batas jaringan dan pemilihan jalur** menambah pemeriksaan per paket dan mencakup pergantian alamat tanpa SDP baru.

## Decision

Gunakan satu predikat terhadap alamat biner kanonik 0018. Bekukan `tailscale_only` saat `answer` berhasil. Terapkan aturan bahkan bila daftar kandidat remote setelah penyaringan kosong.

## Rationale

Acuan memeriksa tujuan dan sumber secara terpisah. Menyaring sekali pada teks tawaran akan membiarkan sumber lain memasuki pemilih jalur lewat STUN.

## Feature design

### Konfigurasi dan rentang

`Config.tailscale_only: bool` bernilai awal `false`. `set_tailscale_only(enabled: bool)` oleh pemilik sebelum negosiasi mengganti pilihan terakhir dan menghasilkan `()`. Setelah `Bound` berakhir, perubahan gagal `WrongState` dan nilai lama tetap berlaku. Renegosiasi tidak membukanya kembali. Urutkan perubahan konfigurasi dan `answer` pada batas yang sama. Bila perubahan menang, seluruh penyaringan sampai datagram pertama memakai nilai baru. Bila jawaban menang, pemanggil perubahan mendapat `WrongState`. Validasi tawaran yang gagal sebelum aktivasi mengembalikan hak pengaturan di `Bound`.

| Bentuk sumber atau tujuan remote | Hasil ketika aktif | Contoh batas |
|---|---|---|
| IPv4 `100.64.0.0/10` | Izinkan bila sepuluh bit awal cocok | `100.64.0.0` dan `100.127.255.255` lolos predikat. `100.63.255.255` dan `100.128.0.0` ditolak |
| IPv4 terpetakan di IPv6 | Uji empat byte IPv4 dengan aturan sama | `::ffff:100.64.0.1` lolos, `::ffff:127.0.0.1` ditolak |
| IPv6 `fd7a:115c:a1e0::/48` | Izinkan bila enam byte awal cocok | `fd7a:115c:a1e0::1` lolos, `fd7a:115c:a1e1::1` dan `::1` ditolak |
| Keluarga atau bentuk lain | Tolak sebelum tindakan jaringan | Teks yang hanya menyerupai prefiks tidak cukup |

Kelayakan port, keluarga soket dan jenis kandidat tetap mengikuti 0018. Lolos predikat tidak menjamin alamat dapat dijangkau.

### Titik penegakan

1. Saring kandidat remote sebelum memakai kuota. Jangan membuat transaksi STUN untuk tujuan terlarang. Tetap bentuk jawaban dari IP lokal yang didukung, termasuk bila aplikasi memilih alamat lokal di luar prefiks.
2. Saring sumber datagram sebelum pemisahan jenis. Jangan menjawab STUN atau meneruskan DTLS dan SRTCP dari sumber terlarang. Tidak ada pembaruan RTT, persetujuan, statistik media atau pilihan calon.
3. Periksa lagi saat menambahkan calon, menetapkan tujuan dan mengirim ke jaringan, termasuk percobaan ulang. Alamat tak sah tidak boleh memicu pelebaran otomatis ke mode biasa. Hanya `Checking` awal tanpa tujuan yang boleh menunggu sampai pemilik menutup sesi. Setelah ada tujuan aktif, tenggat 0004 tetap berlaku sekalipun semua penggantinya tersaring.
4. Peer yang lolos tetap melewati 0004 dan 0005. Tidak ada integrasi akun atau keputusan izin desktop. Jangan mencatat kredensial, SDP mentah atau paket terlarang.

### Skenario uji

| Kriteria | Masukan dan tindakan | Hasil yang diperiksa |
|---|---|---|
| AC-1 | Uji seluruh pasangan alamat batas pada tabel, termasuk bentuk heksadesimal terpetakan dan mode mati. | Keputusan identik untuk alamat ekuivalen. Loopback dapat menyelesaikan sesi hanya di mode biasa. |
| AC-2, AC-3 | Masukkan kandidat campuran dan datagram dari LAN di luar rentang, termasuk permintaan STUN dengan kredensial benar. | Catatan tujuan dan sumber menunjukkan nol keluaran ke alamat terlarang. Tidak ada calon atau perpanjangan izin. |
| AC-2, AC-3 | Saat A sah aktif, nominasikan B di luar rentang lalu berikan balasan lama B. | Seluruh data tetap ke A, tidak ada putus akibat B. Perubahan mode saat aktif gagal. |
| AC-4 | Gunakan alamat lokal pilihan aplikasi dan peer dalam rentang dengan sidik salah. | Alamat lokal tetap ada dalam SDP, tetapi tidak ada `Connected` atau media. |
| AC-1, AC-2 | Balapkan pengaktifan mode dengan `answer`, paksa kedua urutan pada percobaan terpisah. | Seluruh kandidat dan datagram pertama mengikuti perubahan yang sukses. Jika jawaban lebih dulu, perubahan gagal dan kebijakan tidak bercampur. |
| AC-2, AC-3 | Hentikan respons dari A dan berikan hanya nominasi B terlarang sampai izin A berakhir. | Sesi putus sekali karena `ConsentExpired` tanpa datagram ke B dan tanpa kembali ke mode menunggu awal. |

## Build plan

1. Periksa predikat biner dan satu sesi di jaringan uji terkendali. (AC-1, AC-4)
2. Amati seluruh datagram pada kedua sisi selama pemeriksaan dan migrasi. (AC-2, AC-3)
3. Ulangi dengan daftar kosong, mode biasa dan identitas salah. (AC-3, AC-4)

## Consequences

**Perbedaan dari C** berupa penolakan perubahan mode setelah jawaban, sesuai waktu pengaturan yang dinyatakan header publik. Aplikasi perlu sesi baru untuk mengubah kebijakan. Tinjauan GA perlu menyertakan bukti tidak ada keluaran ke alamat terlarang dan dokumentasi bahwa prefiks `100.64.0.0/10` juga dipakai di luar Tailscale.

## References

[Plan 2](../plan/02-sesi-dan-transport.md) · [tailrtc_is_tailscale_sockaddr](../../tailrtc/src/tailrtc_transport.c#L21) · [Filter kandidat](../../tailrtc/src/tailrtc.c#L537) · [Pemeriksaan keluar](../../tailrtc/src/tailrtc_transport.c#L344) · [Filter masuk](../../tailrtc/src/tailrtc_transport.c#L633) · [run_tailscale_only_rejection_scenario](../../tailrtc/tests/session/negotiation.c#L223)

[RFC 6598](https://datatracker.ietf.org/doc/html/rfc6598) · [RFC 4291](https://datatracker.ietf.org/doc/html/rfc4291) · [Alamat IP Tailscale](https://tailscale.com/kb/1015/100.x-addresses)

Terkait dengan [0004 · Pemilihan peer dan persetujuan ICE](0004-pemilihan-peer-dan-persetujuan-ice.md) · [0005 · Identitas peer dan proteksi transport](0005-identitas-peer-dan-proteksi-transport.md) · [0018 · IPv6 dan operasi dua keluarga alamat](0018-ipv6-dan-operasi-dua-keluarga-alamat.md) · [0019 · Migrasi alamat peer](0019-migrasi-alamat-peer.md) · [0024 · Pengirim pada tiga sistem operasi](0024-pengirim-pada-tiga-sistem-operasi.md).
