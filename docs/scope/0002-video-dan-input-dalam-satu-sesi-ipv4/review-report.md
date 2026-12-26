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
