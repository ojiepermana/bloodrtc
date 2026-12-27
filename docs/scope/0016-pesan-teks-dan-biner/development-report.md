# Verifikasi 0016 · Pesan teks dan biner

[Developer](resume-report.md) menambahkan [antrean sesi](../../../datachannel.blood) dan pemeriksaan [fragmen SCTP](../../../native/sctp.c). Pemimpin menulis tes dan menguji API publik pada IPv4. Tahap rancangan tetap diadopsi. Batas SDP sudah dihitung oleh [select_application](../../../sdp.blood).

| Kriteria | Hasil pengamatan |
| --- | --- |
| AC-1 | [Chromium](../../../scripts/browser-ipv4.mjs) menerima string `é`, biner `00 ff 00`, string kosong dan ArrayBuffer kosong. [Probe](../../../probe.blood) memeriksa byte setiap balasan. Dua sesi Blood juga memeriksa empat callback berurutan dengan panjang 3, 0, 0, 2 melalui `poll_with`. |
| AC-2 | Saat atribut absen atau bernilai 1.024, 0 dan 300.000, browser menerima tepat 65.536, 1.024, 262.144 dan 262.144 byte. Tambahan satu byte selalu memberi `TooLarge`. Nilai maksimum u64 diterima, sedangkan angka bertanda, eksponen dan luapan ditolak. [Penerima](../../../transport_tests.blood) mengabaikan 262.145 byte, UTF-8 cacat dan dua pengisi kosong yang salah. |
| AC-3 | [Tes native](../../../scripts/sctp_test.c) membaca 80 bagian berisi 1.024 byte, satu SSN, TSN berurutan dan penanda dengan SSN berikutnya. Perubahan PPID di tengah pesan ditolak. Saat 511 slot terpakai, 1.025 byte ditolak dan 1.024 byte masih muat. Browser memeriksa pola 81.920 byte sesudah buffer sumber diubah, lalu menerima `end`. |
| AC-4 | Tanpa `poll` di antara panggilan, pesan satu byte setelah 32 pesan kosong atau dua pesan 256 KiB menghasilkan `QueueFull`. Browser menerima tepat 32 dan 2 pesan dengan isi semula. [Tes sesi](../../../session_tests.blood) membedakan batas, kesiapan dan penutupan. |

## Reproduksi

```sh
blood check
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test
cc -std=c11 -Wall -Wextra -Werror -I.rtc-deps/include scripts/sctp_test.c -L.rtc-deps/lib -lusrsctp -lcrypto -o .blood/sctp_test
.blood/sctp_test
scripts/video-test.sh --main10
scripts/session-test.sh
node scripts/browser-ipv4.mjs --messages
```

Semua perintah selesai dengan kode 0. Hasilnya 118 tes Blood, 18 tes penerima termasuk Main 10, delapan tes sesi dan enam skenario Chromium 161.0.8219.4 lulus. Run `876cd5d3-4594-46de-a062-1115ba181b53` mencatat 6, 6, 7, 7, 32 dan 2 pesan yang dikembalikan. Setiap sesi mendekode gambar A dan B. Lint memberi saran lama tentang ukuran VideoFrame. Pemeriksaan SHA-256 sebelum dan sesudah pengujian cocok. Kembangkan, tiga langkah dan Verifikasi dicentang. Ulasan serta pengujian independen menyusul.

## Pengujian ulang AC-3

[Ulasan pertama](bugs/BUG-001.md) meminta bukti posisi baca antrean. Pemimpin menambah [tes penerima](../../../scripts/video-test.sh) dan dev16b (Astra 6.3 high menurut metadata Codex) mengujinya secara terpisah. Tiga percobaan menahan pesan 1.025 byte beserta penanda. Sesudah itu keduanya diterima sekali sesuai urutan. Tes penerima dengan Main 10 kini lulus 19/19. Kode produksi dan program Chromium tidak berubah.
