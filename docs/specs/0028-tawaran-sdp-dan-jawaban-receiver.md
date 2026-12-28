# 0028. Tawaran SDP dan jawaban Receiver

Beta · [Scope](../scope/0028-tawaran-sdp-dan-jawaban-receiver.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Keputusan

Satu Receiver linear memiliki sesi UDP privat sejak pembuatan sampai pelepasan. Pembuatan menghasilkan satu tawaran tetap dari alamat IPv4 aplikasi, port terikat, origin, kredensial ICE dan sertifikat sesi. Aplikasi membawa tawaran lewat signaling lokal tepercaya. Adaptor di sisi pengirim memanggil `answer` sekali dan menyimpan kedua teks lengkap dalam transaksi dengan bidang privat. Aplikasi menyerahkan transaksi dan teks jawaban yang diterima. Receiver mencocokkan keduanya secara persis sebelum menerima hasil. Pencocokan MID saja dapat meloloskan jawaban sesi lain. Jangan mencatat isi transaksi karena memuat kata sandi ICE.

Validasi dibatasi pada keluaran kanonis pasangan Blood. Periksa identitas dan angka dinamis, lalu seluruh bentuk SDP termasuk baris koneksi. Simpan kandidat, identitas lawan dan hasil negosiasi hanya setelah semua pemeriksaan lulus. Receiver memilih jalur ICE dan menjadi klien DTLS karena jawaban pasif. Pemilihan jalur dan koneksi nyata menunggu 0029. Transaksi dalam proses ini belum menyediakan format antarproses.

## Requirements

* AC-1. Tawarkan BUNDLE berurutan v d dengan satu kandidat host IPv4 lengkap, video recvonly H.264 PT 96 pada 90000 Hz, mode 1, profil 42e01f, rtcp-mux dan data webrtc-datachannel SCTP 5000 dengan batas 262144 byte. Gunakan actpass. Tanpa audio, HEVC, ekstensi, umpan balik atau trickle.
* AC-2. Pengirim asli menjawab sendonly dan passive. Kedua bagian aktif memakai alamat, port, ICE dan sidik SHA-256 yang sama. Hasil kedua API sesuai. Sesi tidak mengklaim sudah terhubung.
* AC-3. Tolak transaksi tertukar, isi jawaban tertukar, sesi lama dan pengulangan. Setelah penolakan awal, jawaban yang benar masih dapat diterapkan tepat sekali.
* AC-4. Tolak bagian hilang atau ditolak, arah, BUNDLE, MID, codec, parameter, alamat, kandidat, identitas, peran atau batas yang menyimpang. Pertahankan keadaan dan lepaskan sumber daya pada kedua jalur.

## Implementasi dan bukti

Bangun API dan validasi di paket RTC, lalu uji mutasi langsung dan dua pasangan di loopback. Jalankan klien eksternal dari skrip paket dan regresi browser pengirim di macOS. Format yang lebih longgar membutuhkan spesifikasi baru. Untuk membatalkan, balikkan commit 0028 bersama tes dan dokumentasi.

* [x] Accepted setelah verifikasi macOS
