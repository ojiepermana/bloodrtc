# Ulasan, main, 2026-12-27

**Peninjau**: Codex Terra 6.1 high (penulis produksi: Sol 6.2; tes dan dokumentasi: Astra 6.3)
**Cakupan**: 12 berkas, perubahan 43f27f0..e63122f
**Putusan**: Changes requested

## Ringkasan

Perubahan menghubungkan NACK terautentikasi ke riwayat RTP dan mengirim paket RTX yang dilindungi SRTP dengan pembatasan pengiriman. Kasus penerima lintas perputaran nomor dan kegagalan UDP telah diperiksa, tetapi cabang RTX tanpa ekstensi TWCC belum diuji pada sesi yang dinegosiasikan.

## Mayor

### 🟠 RTX tanpa TWCC belum diverifikasi, `rtx.blood:146`

**Masalah**: Semua sesi RTX pada `rtx_tests.blood` memakai `repair_offer()`, yang selalu menawarkan ekstensi dan umpan balik TWCC. Uji penerima di `scripts/video-test.sh` juga memakai tawaran tersebut. Akibatnya cabang `entry.twcc_at == 0`, termasuk posisi OSN setelah header tanpa TWCC, tidak diperiksa melalui pengiriman dan pembukaan paket RTX.

**Dampak**: AC-2 berlaku baik ketika TWCC aktif maupun tidak. Kesalahan penentuan header atau penulisan OSN pada peer yang tidak menegosiasikan TWCC dapat lolos dari rangkaian tes dan membuat paket perbaikan tidak dapat dipulihkan.

**Perbaikan yang disarankan**: Tambahkan uji penerima terautentikasi dengan NACK dan RTX yang dinegosiasikan tanpa TWCC; periksa OSN, muatan, marker, timestamp, SSRC dan nomor RTX pada paket yang dibuka. Pertimbangkan juga kombinasi ekstensi playout delay tanpa TWCC.

**Disposisi**: Perlu dilengkapi sebelum penggabungan; ini adalah celah pengujian, bukan klaim bahwa implementasi saat ini terbukti salah.

## Kekuatan

- Uji penerima memeriksa OSN dan muatan tiga paket yang melewati perputaran nomor, termasuk marker dan nomor TWCC baru.
- Pengujian kegagalan UDP memeriksa hitungan sukses, anggaran dan sampel transport sebelum percobaan berikutnya.

## Cakupan pengujian

Tes mencakup negosiasi, SSRC asing, autentikasi dan replay, deduplikasi, batas usia dan slot riwayat, jeda, anggaran serta kegagalan UDP. Jalur RTX tanpa TWCC belum dicakup seperti dijelaskan di atas. Peninjauan ini tidak menjalankan ulang tes.

- [x] Ulasan independen AC-1 sampai AC-4 selesai.

## Tindak lanjut independen TEST-001 · 2026-12-27

**Peninjau**: Codex Terra 6.1 high (penulis produksi: Sol 6.2; tes dan dokumentasi: Astra 6.3)
**Cakupan**: 2 berkas, perubahan 3be7cb7..c2cd295
**Putusan**: Approve

**Disposisi TEST-001**: Selesai. Uji penerima kini menegosiasikan sesi tanpa TWCC untuk RTP tanpa ekstensi dan untuk ekstensi playout delay saja. NACK terautentikasi menghasilkan paket RTX yang dibuka oleh peer; uji memeriksa posisi OSN 513, muatan, marker, timestamp, SSRC dan nomor RTX, serta memastikan urutan dan riwayat TWCC tidak berubah. Kombinasi ini menutup celah AC-2 yang ditemukan pada ulasan sebelumnya. Tidak ditemukan masalah baru dalam tindak lanjut yang diperiksa.

**Bukti pengujian**: `scripts/video-test.sh` dijalankan pada c2cd295 dan berhasil: 5 dipilih, 5 dijalankan, 5 lulus, 0 gagal. Ulasan ini tidak menjalankan ulang pemeriksaan lain yang tercatat dalam laporan pengembangan.
