# 0001 · Acuan pemeriksaan demo

Pemeriksaan ini berlaku untuk kode di `05890a0`. [Demo](../../../main.blood#L3) hanya menampilkan satu contoh. Untuk mengamati masukan lain, gunakan salinan sementara [fungsi Blood](../../../rtp_rtcp.blood#L4). Kriteria berikut diambil dari [implementasi C](../../../tailrtc/src/rtp_rtcp.c#L23) dan [contoh RTT di pengujian C](../../../tailrtc/tests/test_rtp_packetizer.c#L691).

| Kriteria | Hasil yang harus terlihat |
| --- | --- |
| Header RTP | ID 1 sampai 14 aktif pada setiap posisi. Tanpa ekstensi, panjangnya 12 byte. Satu ekstensi menghasilkan 20 byte dan dua menghasilkan 24 byte, termasuk pengisi. Periksa seluruh pasangan ID bertipe `u8`. |
| Pengemasan | Setiap batas menyumbang 12 bit terendah, dengan minimum di atas dan maksimum di bawah. Periksa nilai nol, batas `0xFFF`, dan nilai yang melampauinya pada tiap posisi. |
| RTT | RTT nonpositif atau NaN mempertahankan kedua batas. RTT positif di bawah 3 ms memberi maksimum 0 ms, mulai 3 hingga sebelum 15 memberi 20 ms, mulai 15 hingga sebelum 20 mempertahankan kedua batas, dan mulai 20 memberi 100 ms. Saat batas berubah, minimum menjadi nol. |
| Demo | ID 5 dan 0 serta RTT 20 ms menghasilkan satu baris dengan panjang 20 byte dan jeda maksimum 100 ms. |

Jalankan tiga tes bawaan tanpa cache. Periksa keluaran program secara terpisah. Uji fungsi dengan nilai awal yang memiliki minimum dan maksimum bukan nol agar perubahan salah satu batas terdeteksi. Pemeriksaan ini tidak mencakup isi paket, koneksi, atau pemutaran di browser.

Subagent `architect01` memeriksa acuan secara statis. Metadata Codex mengonfirmasi `gpt-6.3-astra` dengan upaya `xhigh`. Koordinator mencatat kriteria tanpa membuat spesifikasi atau mengubah fitur.
