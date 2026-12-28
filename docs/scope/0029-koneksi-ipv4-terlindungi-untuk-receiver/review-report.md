# Ulasan 0029, main, 2026-12-28

**Peninjau** GPT-6 Codex, agen independen. Sol (gpt-6.2-sol) menulis kode dan tes. Astra menyusun spesifikasi dan bukti verifikasi.

**Cakupan** Seluruh 19 berkas staged terhadap `da6338e894eaed818331886979d933ed860b4b8b`. Tree yang diulas `0fdba292dbcfbedbd9a501b10936850d74fa4ca8`.

**Verdict** Approve

## Ringkasan

Receiver memakai kembali loop sesi untuk nominasi ICE, verifikasi DTLS, penerimaan SRTP dan penutupan. Saya memeriksa seluruh diff terhadap Plan 07, spesifikasi 0027 sampai 0029 dan aturan repositori. Kelima temuan sebelumnya sudah ditangani. Tidak ada temuan terbuka.

## Riwayat dan hasil pemeriksaan ulang

Ulasan pertama oleh gpt-6.3-astra pada tree `b444ccbef7ec037146b6d0b795480bf7ef574bee` mencakup 18 berkas dan menghasilkan **Changes requested**.

* 🟠 Major ditutup, `packages/rtc/ice.blood:531`. Uji UDP di `scripts/session-test.sh:306` membuktikan 403 saat nominasi menghasilkan satu ConsentRevoked, port bebas dan Closed. Uji di `packages/rtc/receiver_transport_tests.blood:58` membedakan peran keliru dan nominasi terlarang dari pemeriksaan balik yang sah.
* 🟠 Major ditutup, `packages/rtc/session.blood:570` dan `packages/rtc/receiver.blood:148`. Uji di `packages/rtc/receiver_transport_tests.blood:188` dan baris 212–223 mencakup pelapor berbeda, padding 3, 0, 4 dan 5 pada muatan empat byte, lalu paket sah berikutnya.
* 🟡 Minor ditutup, `packages/rtc/receiver.blood:10`. Komentar impor dan panduan paket menjelaskan tanggung jawab aplikasi atas asal dan keutuhan pasangan SDP.

Ulasan kedua oleh gpt-6.3-astra pada tree `3315f0a7cb5bd812e736367c1408233e0ba6538d` mencakup 18 berkas dan menghasilkan **Approve with nits**.

* 🟡 Minor ditutup, `packages/rtc/media.blood:239`. Sesudah autentikasi datagram, Receiver mencocokkan SSRC setiap RR sebelum menghitung atau membaca blok laporan. Di `packages/rtc/receiver_transport_tests.blood:194–205`, SR diikuti RR pelapor lain mempertahankan hitungan 1. RR yang sesuai menaikkannya menjadi 2. Replay video tetap ditolak dan paket baru diterima.
* ⚪ Nit ditutup, `packages/rtc/ice.blood:39`. Komentar membedakan waktu awal tenggat pada Receiver dan pengirim.

## Kekuatan

* Peran ICE terpisah dari peran DTLS. Pemeriksaan balik tidak memilih jalur Receiver. Pengirim tanpa `receiver_ssrc` tetap memproses RR dari pelapor mana pun sesuai perilaku sebelumnya.
* Konteks video terpisah di `packages/rtc/native/transport.c:778` menjaga riwayat replay saat penyedia membuang stream SRTCP yang cacat. Uji native mencakup kegagalan pemasangan konteks kedua dan ketiga.

## Cakupan uji

Pada macOS arm64 saya menjalankan `BLOOD_NO_VERDICT_CACHE=1 blood test -k '0029'`. Ketujuh tes lulus tanpa ada yang dilewati. Pemeriksaan `git diff --cached --check da6338e` dan `sh -n` untuk ketiga skrip juga lulus.

[Laporan verifikasi](development-report.md) mencatat 149 tes workspace, 149 tes paket, 18 tes sesi, dua proses Blood, penyedia native dan regresi pengirim. Satu kegagalan sementara tes 0015 AC-3 saat eksekusi bersamaan lulus saat diuji terpisah. Penyebabnya belum dipastikan. Uji akhir termasuk pengulangan Host dan Chromium tetap menjadi tahap tersendiri.
