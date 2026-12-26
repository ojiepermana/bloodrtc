# 0002. Video dan input dalam satu sesi IPv4 · done

[Indeks scope](index.md) · Sesi dan transport · Fase 1. Sesi pertama

Aplikasi memasok alamat lokal dan deskripsi sesi (SDP) yang ditawarkan browser. Jalur pertama memakai H.264 dan satu kanal `input` melalui loopback atau LAN IPv4. Pemeriksaan alamat, verifikasi identitas peer dan perlindungan media serta data masuk sejak fase ini.

**Done when:** Browser menampilkan video yang dikirim aplikasi, aplikasi menerima satu pesan input dan dapat membalasnya, lalu sesi ditutup dan port lokal bebas kembali.

## Tahapan

* [x] Rancang (spec) · `/architect Video dan input dalam satu sesi IPv4`
* [x] Kembangkan · `/develop Video dan input dalam satu sesi IPv4`
    * [x] Tampilkan video H.264 lewat satu sesi IPv4 setelah alamat dan identitas peer terverifikasi. (AC-1, AC-2, AC-3)
    * [x] Terima input dari browser dan kirim balasan melalui kanal yang sama. (AC-4)
    * [x] Dukung video tanpa kanal, tolak identitas yang salah dan lepaskan port setelah sesi ditutup di loopback maupun LAN. (AC-2, AC-3, AC-5)
* [x] Verifikasi · `/check verify Video dan input dalam satu sesi IPv4`
* [x] Uji · `/test Video dan input dalam satu sesi IPv4`

[Spesifikasi 0002](../specs/0002-video-dan-input-dalam-satu-sesi-ipv4.md) · [API sesi](../../session.blood) · [Ulasan](0002-video-dan-input-dalam-satu-sesi-ipv4/review-report.md) · [Hasil uji](0002-video-dan-input-dalam-satu-sesi-ipv4/test-report.md)

## Batas sesi

* Satu sesi menghubungkan satu aplikasi pengirim dengan satu peer. Browser memberi penawaran, aplikasi meneruskan SDP serta IP lokal, dan mesin menghasilkan jawaban. Media dan kontrol berbagi port UDP melalui `rtcp-mux`.
* Tawaran memerlukan satu bagian video yang cocok. Arahnya bisa menonaktifkan kiriman. Audio maupun aplikasi SCTP bersifat opsional. Bagian tambahan tidak menghasilkan pengirim kedua.
* Target interoperabilitas transport mencakup DTLS 1.2 dengan `use_srtp` dan profil `SRTP_AES128_CM_SHA1_80`. Identitas dari SDP bergantung pada jalur signaling yang dipercaya aplikasi. Pemilihan alamat saja tidak membuktikan identitas pengguna.

[Sebelumnya 0001. Demo header RTP dan jeda pemutaran](0001-demo-header-rtp-dan-jeda-pemutaran.md) · [Berikutnya 0003. Jawaban SDP untuk beberapa bagian media](0003-jawaban-sdp-untuk-beberapa-bagian-media.md)
