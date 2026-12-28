# 0029. Koneksi IPv4 terlindungi untuk Receiver

GA · [Scope](../scope/0029-koneksi-ipv4-terlindungi-untuk-receiver.md) · [Plan 07](../plan/07-receiver-native-macos.md)

## Keputusan

Pakai satu sesi privat dan satu pemilik I/O per Receiver. Pertahankan transaksi 0028 dan keadaan Bound setelah penerapan jawaban. Untuk dua proses, pengirim mengirim kembali tawaran asli lengkap dan jawaban lengkap melalui signaling lokal tepercaya. Adaptor impor transaksi menerima pasangan itu dari pengirim. Receiver membandingkannya dengan tawaran tertunda dan memvalidasi jawaban seperti sebelumnya. Aplikasi menjamin asal dan keutuhan pasangan. Jangan menyimpan SDP di log atau membuat pasangan baru dari tawaran lokal saat menerima jawaban.

## Requirements

* AC-1. Mulai sekali setelah jawaban sah. Receiver memilih satu kandidat IPv4 dari jawaban, menjawab pemeriksaan sah tanpa berpindah peer, mengirim pemeriksaan ICE controlling dan menominasikan dengan USE-CANDIDATE. Hanya respons sukses terautentikasi untuk transaksi nominasi hidup dari IP dan port itu yang mengizinkan DTLS. Peran klien DTLS berasal dari jawaban passive. Pertahankan alur pengirim controlled termasuk saat ia klien DTLS.
* AC-2. Kedua proses mencapai Connected sekali setelah persetujuan, kecocokan sidik SHA-256 SDP dengan sertifikat DTLS dan pemasangan proteksi dua arah. Gunakan poll sesi yang sama. Connected belum menjamin kanal atau frame siap.
* AC-3. Buktikan RTP terlindungi dari pengirim dan laporan RTCP terlindungi ke pengirim. Batasi penerimaan pada peer aktif, persetujuan segar, SSRC jawaban dan PT 96 untuk video. Buang paket dini, sumber lain, kerusakan dan replay. Riwayat replay RTP tetap berlaku setelah pemrosesan RTCP. Paket sah berikutnya tetap diterima.
* AC-4. Pakai batas waktu sesi dan pemeriksaan persetujuan berkala. Hanya jawaban sah untuk transaksi sendiri memperbarui izin. Setelah 30 detik tanpa persetujuan, penolakan aktif, sidik berbeda atau penutupan, hentikan pengiriman, akhiri sesi sekali dan bebaskan port. Kedua pemilik dapat menutup sebelum mulai, saat ICE, saat DTLS dan setelah tersambung. Pertahankan semantik penutupan lokal dan pelepasan linear.
* AC-5. Pengirim lama tetap lulus tes paket, Host dan browser di macOS arm64.

## Build plan

1. Perluas API Receiver dengan impor transaksi tepercaya, mulai, poll, inspeksi fase dan tutup. Gunakan sesi, soket dan jam yang ada. Pisahkan peran ICE dari DTLS dan batasi perubahan seleksi jalur pada Receiver (AC-1, AC-2).
2. Tambahkan pemeriksaan SRTP melalui libsrtp dengan keadaan replay terpisah dari pembersihan stream SRTCP. Gunakan kunci masuk hasil DTLS. Pelepasan juga mencakup pemasangan yang gagal sebagian. Hindari mesin transport kedua agar batas izin dan penutupan tetap sama (AC-3, AC-4).
3. Uji dua proses Blood di loopback macOS dengan signaling sementara privat, tanpa penghubung media. Buktikan paket sah dua arah dan penolakan melalui jalur penerimaan nyata. Uji identitas, izin kedaluwarsa, tutup pada kedua sisi, satu akhir dan pengikatan ulang port. Jalankan regresi pengirim (AC-1 sampai AC-5).

Tidak ada migrasi data. Kanal input dan perakitan H.264 menunggu 0030 dan 0031. Untuk membatalkan, balikkan commit 0029 dan jalankan regresi pengirim.

* [x] Accepted setelah verifikasi macOS
