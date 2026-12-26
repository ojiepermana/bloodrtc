# Tinjauan main, 2026-12-26

**Peninjau** GPT-6.2 Sol (penulis GPT-6.3 Astra)

**Cakupan** 18 berkas pada `main` terhadap `origin/main`, dari `11d537f` sampai `8ec19f1`

**Putusan** Changes requested

## Ringkasan

Pengujian Chromium memperlihatkan dua gambar berurutan, satu balasan teks dan pengikatan ulang port. Dalam percobaan tambahan, kanal kehilangan satu pesan teks yang masih berada dalam batas jawaban SDP dan pesan kecil berikutnya juga hilang. Pengujian persetujuan ICE baru mencakup penundaan singkat sebelum aktivasi.

## Major

### 🟠 Satu pembacaan parsial menutup kanal input, `native/sctp.c:170`

**Masalah** — Jawaban mengumumkan batas penerimaan 262.144 byte di `sdp.blood:245`. Ketika `usrsctp_recvv` mengembalikan potongan pesan tanpa `MSG_EOR`, pengikat mengembalikan nilai negatif. Akibatnya `session.blood:214` membebaskan asosiasi dan menghapus kanal terpilih.

**Dampak** — Pada Chromium loopback, saya mengirim teks ASCII 245.760 byte melalui kanal `input`, lalu pesan kecil yang diharapkan probe 250 ms kemudian. Browser masih menunjukkan kanal terbuka. Probe mencatat satu OPEN, dua gambar dan nol pesan hingga tutup. Sebagai pembanding, teks 65.536 byte mencapai pemeriksaan isi probe sehingga memicu kesalahan karena isinya berbeda dari pesan yang diharapkan. Aplikasi kehilangan masukan dan kemampuan membalas pada kanal yang sama (AC-4).

**Saran perbaikan** — Bedakan pembacaan parsial dari kegagalan terminal. Simpan potongan dengan batas ukuran hingga akhir pesan dan kirim satu peristiwa utuh. Jika tahap 0002 mendukung ukuran lebih kecil, nyatakan batas yang benar pada jawaban dan pastikan pesan sah berikutnya tetap diterima. Uji satu pesan tepat pada batas dan satu pesan pendek sesudahnya.

### 🟠 Uji izin belum memeriksa penghentian sesi aktif, `scripts/browser-ipv4.mjs:97`

**Masalah** — Perantara UDP menahan tiga balasan, lalu meloloskan balasan berikutnya. Probe sukses berhenti sekitar 2,6 detik setelah terhubung di `probe.blood:90`. Tes Blood juga belum menguji pencabutan atau kedaluwarsa izin di `ice.blood:150` dan `session.blood:161`.

**Dampak** — Seluruh skenario saat ini dapat tetap lulus bila sesi terus mengirim setelah izin peer habis atau dicabut. Spesifikasi 0002 mensyaratkan penghentian saat izin berakhir dan menerapkan pemeriksaan keamanan 0004 sejak sesi pertama.

**Saran perbaikan** — Uji jalur aktif dengan waktu terkendali pada 29.999 dan 30.000 ms, termasuk antrean yang masih berisi data dan balasan terlambat. Periksa juga 403 sah dari tujuan aktif. Pastikan tidak ada kiriman aplikasi sesudah batas, hanya satu peristiwa putus dengan alasan yang tepat, dan port bisa diikat ulang.

## Kekuatan

- Aktivasi memeriksa persetujuan ICE dan identitas DTLS sebelum membuka jalur aplikasi. Pengamatan UDP menguji keluaran dini secara langsung.
- Uji pengikatan ulang mempertahankan proses pengirim tetap hidup sehingga penutupan proses tidak dapat menyamarkan kebocoran soket.

## Cakupan pengujian

`blood check` dan `blood test` lulus dengan 14 tes, termasuk lima hasil dari cache. `node scripts/browser-ipv4.mjs` lulus dalam 12 skenario, termasuk loopback, LAN pada komputer yang sama, dua peran DTLS, sidik salah dan penutupan dari callback. Percobaan tambahan memakai variasi Playwright di memori dengan probe yang sama. Kondisi pesan besar dan berakhirnya izin belum menjadi regresi otomatis.

# Tinjauan ulang main, 2026-12-26

**Peninjau** GPT-6.2 Sol (penulis GPT-6.3 Astra)

**Cakupan** 21 berkas pada `main` terhadap `origin/main`, dari `11d537f` sampai `96f461a`. Pemeriksaan ulang berfokus pada perubahan setelah `127a178`.

**Putusan** Approve

## Ringkasan

Kedua temuan Major pada ulasan pertama selesai. Chromium menerima balasan berurutan untuk pesan besar dan pesan pendek berikutnya pada kanal yang sama. Saat izin ICE dicabut atau kedaluwarsa, sesi berhenti dengan alasan yang tepat dan port langsung bisa dipakai kembali.

## Kekuatan

- [BUG-001](bugs/BUG-001.md) selesai untuk AC-4. `native/sctp.c:178` meneruskan penanda akhir pesan. `session.blood:219` merakit potongan sampai 262.144 byte, memeriksa SID dan PPID, serta membuang sisa pesan yang ditolak sampai akhir. Pada ukuran 245.760 dan 262.144 byte, probe memeriksa setiap byte dan mencatat satu pembukaan kanal serta tepat dua pesan per skenario. Browser memeriksa isi dan urutan kedua balasan.
- [BUG-002](bugs/BUG-002.md) selesai untuk AC-2 dan AC-5. `session_tests.blood:214` dan `session_tests.blood:255` menguji batas 29.999 dan 30.000 ms, respons terlambat, penolakan dari sumber yang salah, autentikasi keliru, serta pengosongan antrean sebelum pengiriman. Pada percobaan UDP, 403 sah menghasilkan satu `ConsentRevoked`. Enam pembaruan tanpa jawaban menghasilkan satu `ConsentExpired`. Kedua kasus mencatat nol datagram aplikasi dini maupun terlambat. Probe menolak kiriman dan poll berikutnya. Pengikatan ulang port berhasil saat proses pengirim masih hidup.

## Cakupan pengujian

`blood check` lulus. `BLOOD_NO_VERDICT_CACHE=1 blood test` dan `BLOOD_NO_VERDICT_CACHE=1 blood test --engine native --release` masing-masing meluluskan 17 tes. Uji di `session_tests.blood:199` juga memeriksa pemulihan setelah batas ukuran terlewati atau identitas potongan berganti.

`node scripts/browser-ipv4.mjs` keluar dengan kode 0 untuk 16 skenario Chromium dalam percobaan `a490df69-a4b5-4ab6-9daa-234bff4c3b57`. Keempat regresi tambahan lulus di loopback. Pengujian LAN menggunakan antarmuka IPv4 pada komputer yang sama.

## Tinjauan status 0002 · 26 Desember 2026

**Approve** · GPT-6.2 Sol (penulis GPT-6.3 Astra) · 4 dokumen pada `main`, `604c4d8..1730c9e`.

Status `done` dan `Accepted` sesuai dengan ulasan independen dan [hasil uji AC-1 sampai AC-5](test-report.md). Kedua indeks mencatat 24 spesifikasi lain berstatus `Proposed`. Semua tautan baru berfungsi. Kode dan tes identik dengan revisi yang disetujui (`96f461a`) dan diuji (`0d0123a`).
