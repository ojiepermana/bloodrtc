# Review, main, 2026-12-27

**Reviewed by**: gpt-6.2-sol high (review22, penulis memakai Astra 6.3)

**Scope**: 16 berkas pada `main`, revisi `abf0ae6..3ac469f` termasuk pengujian

**Verdict**: Approve with nits

## Ringkasan

Pemilik sesi memeriksa permintaan pekerja dengan hasil negosiasi terbaru dan membatasi pekerjaan tiap putaran. Ketika UDP sibuk, pemilik menyimpan datagram DTLS sambil memberi giliran pada audio dan video. Satu catatan kecil menyangkut bukti penutupan eksternal pada AC-4.

## Minor

### 🟡 Skenario dua penutup eksternal terlewat, `scripts/session-test.sh:411`

**Masalah**. Panggilan `stop_busy(true)` dan `stop_busy(false)` memakai nilai bawaan `external = false`. Keduanya melewati `Fixture.hold` dan `Fixture.join_callers`. [Laporan verifikasi](development-report.md) baris 10 juga menyebut dua penutup eksternal saat ketiga antrean penuh.

**Dampak**. Uji bisa tetap lulus jika pemilik gagal membangunkan salah satu penutup dalam kondisi sibuk itu. Uji penutupan eksternal terpisah memakai beban berbeda.

**Usulan**. Tambahkan `stop_busy(false, true)?` pada fixture AC-4 dan cocokkan hasilnya dengan laporan. Dua pemanggil perlu kembali setelah satu peristiwa putus dan pelepasan port.

## Kekuatan

* Pemilik memeriksa ulang arah media sebelum mengambil salinan Opus dari pekerja. Penutupan juga melepaskan pengirim balasan yang masih menunggu.
* Pemisahan penerimaan oleh DTLS dan pengiriman lewat UDP menjaga posisi SCTP. Penyedia mengingat jenis paket yang disiapkan saat timer sesi lain menambahkan kontrol.

## Cakupan uji

Saya meninjau diff dan [hasil verifikasi pengembang](development-report.md). Hasil eksekusi berasal dari pengembang.

* AC-1. Lima tugas menerbitkan media, pesan, batas bitrate dan statistik. Penerima memeriksa penanda tiap jalur dan isi 16 pesan. Uji renegosiasi menolak Opus yang menunggu.
* AC-2. Saat saldo video negatif, audio dan SCTP mendapat giliran. Dengan 200 kontrol sintetis, setiap putaran menerima paling banyak 64 dan tetap melayani video serta ICE.
* AC-3. Fixture memeriksa kesamaan datagram saat percobaan ulang, pelepasan slot lama, audio baru dan 33 pesan berurutan yang tiap pesannya tiba sekali.
* AC-4. Uji mencakup penutupan dari callback, izin kedaluwarsa, pelepasan port dan pekerja yang menunggu. Temuan di atas merinci kasus penutup eksternal pada revisi ini.
