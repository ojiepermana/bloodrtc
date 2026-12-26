# 0018. IPv6 dan operasi dua keluarga alamat · in-progress

[Indeks scope](index.md) · Jangkauan jaringan · Fase 7. Jaringan

Sesi dapat melayani IPv4 dan IPv6 termasuk alamat IPv4 yang terpetakan dalam IPv6. Aplikasi memasok alamat lokal. Kandidat dari SDP peer berupa IP numerik dan port UDP untuk komponen pertama.

**Done when:** Peer IPv4 dan IPv6 dapat mencapai sesi melalui alamat yang sesuai. Bentuk terpetakan tetap dikenali sebagai tujuan yang sama. Pada sistem yang hanya menyediakan IPv4, jawaban hanya menawarkan alamat yang dapat digunakan.

## Tahapan

* [x] Rancang (spec) · `/architect IPv6 dan operasi dua keluarga alamat`
* [ ] Kembangkan · `/develop IPv6 dan operasi dua keluarga alamat`
    * [ ] Layani IPv4 dan IPv6 pada satu port serta samakan identitas alamat IPv4 yang terpetakan. (AC-1, AC-2)
    * [ ] Saring kandidat lokal dan remote sesuai kemampuan soket yang tersedia. (AC-3, AC-4)
    * [ ] Bedakan hasil simulasi dari konektivitas yang dibuktikan pada jaringan nyata. (AC-1, AC-3)
* [ ] Verifikasi · `/check verify IPv6 dan operasi dua keluarga alamat`
* [ ] Uji · `/test IPv6 dan operasi dua keluarga alamat`

[Spesifikasi 0018](../specs/0018-ipv6-dan-operasi-dua-keluarga-alamat.md)

## Batas jaringan

* Mode Tailscale menyaring alamat peer. Koneksi ke jaringan tersebut, keanggotaan perangkat, identitas pengguna dan izin kendali desktop tetap tanggung jawab aplikasi serta lingkungan jaringan.
* Jalur utama memakai alamat langsung dan pemeriksaan konektivitas. Migrasi memindahkan tujuan sesi yang sama. Penggantian kredensial atau pembentukan ulang ICE merupakan kemampuan berbeda.
* Dukungan IP numerik membatasi bentuk kandidat SDP yang bisa dipakai langsung. Keberadaan atribut `ice-options:trickle` di jawaban acuan belum menyediakan operasi publik untuk menambahkan kandidat belakangan.

[Sebelumnya 0017. Pemulihan dan urutan pesan](0017-pemulihan-dan-urutan-pesan.md) · [Berikutnya 0019. Migrasi alamat peer](0019-migrasi-alamat-peer.md)
