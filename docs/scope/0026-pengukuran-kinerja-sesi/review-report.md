# Ulasan independen Sol pada macOS

Ulasan pertama atas `2548fd9..0eef9b0` meminta perubahan. Satu temuan utama pada `scripts/measure.mjs:35,199` dan `scripts/measure-metrics.mjs:122` menyangkut identitas lingkungan yang hilang. Dua temuan ringan pada `scripts/measure-metrics.mjs:56,123` menyangkut duplikat asli dan RTX serta kesesuaian fase. [BUG-002](bugs/BUG-002.md) mencatat reproduksi dan penyelesaian di `977db0f`.

## Ulasan kedua

Reviewer Sol yang baru menyetujui kesepuluh berkas pada `2548fd9..977db0f`. Astra menulis kode dan tes. Tidak ada temuan tersisa.

Saya meninjau seluruh perubahan pengukuran satu sesi Blood dan Chrome di macOS. Perbaikan mencakup identitas lingkungan, kesesuaian fase dan duplikat paket lintas jalur dari ulasan pertama. Semua temuan itu selesai. Pengukuran baru mendukung laporan macOS dengan batas durasi, beban dan jenis bukti yang jelas.

## Strengths

* Pembanding memeriksa metadata sistem dan transport kedua revisi, urutan fase, serta pengaturan jaringan yang terekam. Jika satu nilai hilang, pembanding mengeluarkan pasangan itu hanya untuk metrik terkait.
* Rekaman lokal menyimpan sampel mentah dan penanda waktu pada tiap titik ukur. Laporan membedakan kehilangan yang disuntikkan, statistik browser serta hasil pencocokan paket terkendali. Pengukuran awal yang kurang lengkap ditandai sebagai riwayat.

## Test coverage

Sebelas uji acuan lulus melalui `node --test scripts/measure-metrics.test.mjs`. Pengujian mencakup kedatangan paket asli dan RTX dalam kedua urutan, batas waktu, data hilang, interupsi pada data pembanding, ketidakcocokan fase dan lingkungan, serta jeda antarfase. Pada salinan dalam memori dari dua sesi nyata, pembanding menolak penghapusan kernel, DTLS, SRTP dan IPv6 satu per satu di kedua sisi, serta perubahan jaringan pada satu fase.

Pemutaran ulang dari data mentah mencocokkan 18 sesi, 2.474 jeda dan tiga ringkasan. Saya mencocokkan 18 baris tabel terbaru dengan rekaman mentah dan menghitung 112 balasan ping pada tiga fase utama. `git diff --check 2548fd9..977db0f` lulus. Uji akhir langsung di macOS tetap menjadi tahap Tester.
