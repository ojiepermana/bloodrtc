# 0021. Renegosiasi dalam sesi aktif · done

[Indeks scope](index.md) · Integrasi dan kompatibilitas · Fase 8. Sesi terpadu

Penawaran berikutnya dapat mengaktifkan atau menonaktifkan Opus, memperbarui PT audio, stereo, arah kirim video dan batas pesan pada asosiasi yang ada. Identitas video, profil, PT, RTX yang sudah dipilih, ekstensi dan umpan balik video tetap terkait sesi awal.

**Done when:** Audio dapat mulai dan berhenti di tengah sesi. Video dan pesan dapat dilanjutkan pada transport yang sama. Tawaran yang mengganti MID, codec atau PT video ditolak tanpa membentuk sesi baru.

## Tahapan

* [x] Rancang (spec) · `/architect Renegosiasi dalam sesi aktif`
* [x] Kembangkan · `/develop Renegosiasi dalam sesi aktif`
    * [x] Terapkan perubahan Opus dan arah video sambil mempertahankan koneksi dan pertukaran pesan. (AC-1, AC-2)
    * [x] Pertahankan sesi dan versi lama bila revisi ditolak atau jawaban gagal disusun. (AC-3, AC-5)
    * [x] Ubah batas pesan pada asosiasi yang ada tanpa menerbitkan revisi sebagian saat pengiriman atau penutupan. (AC-4, AC-5)
* [x] Verifikasi · `/check verify Renegosiasi dalam sesi aktif`
* [x] Uji · `/test Renegosiasi dalam sesi aktif`
* [x] Ulasan independen · [Hasil](0021-renegosiasi-dalam-sesi-aktif/review-report.md)

[Verifikasi](0021-renegosiasi-dalam-sesi-aktif/development-report.md) · [Pengujian](0021-renegosiasi-dalam-sesi-aktif/test-report.md) · [Spesifikasi 0021](../specs/0021-renegosiasi-dalam-sesi-aktif.md)

[Sebelumnya 0020. Pembatasan alamat Tailscale](0020-pembatasan-alamat-tailscale.md) · [Berikutnya 0022. Pengiriman serentak saat jaringan sibuk](0022-pengiriman-serentak-saat-jaringan-sibuk.md)
