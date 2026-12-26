# bloodrtc

**bloodrtc** adalah proyek untuk menulis ulang [TailRTC](tailrtc/README.md) dari C11 ke Blood. Mesin WebRTC ini mengirim video dan audio desktop ke browser serta menerima input pengguna melalui DataChannel.

> **Sumber asli dan kredit**
>
> [Lewis Orton](https://lewiso.com/about) mengembangkan TailRTC sebagai bagian dari [LewisOrton/tailremote](https://github.com/LewisOrton/tailremote). Proyek bloodrtc mengacu pada [kode sumber TailRTC di commit `1ee59df1`](https://github.com/LewisOrton/tailremote/tree/1ee59df171ee3bb47fc11d02872c69a93b304280/tailrtc) yang dirilis dengan lisensi [GNU AGPL-3.0](LICENSE).

**Status saat ini — perencanaan.** Langkah pertama adalah mempelajari kode dan pengujian TailRTC untuk menyusun rencana. Cakupan fitur dan spesifikasi Blood belum ditetapkan. Pekerjaan implementasi dilanjutkan setelah ketiga tahap dokumentasi selesai.

## Urutan kerja

| Tahap | Pertanyaan utama | Hasil yang diharapkan |
| --- | --- | --- |
| 1. [Plan](docs/plan/) | Bagaimana TailRTC bekerja dan bagian mana yang perlu dipelajari lebih dulu? | Peta modul, hubungan antarmodul, dependensi eksternal, risiko, dan urutan pengerjaan. |
| 2. [Scope](docs/scope/) | Dari hasil pemetaan, apa yang akan didukung bloodrtc? | Batas fitur, platform, dan kompatibilitas yang ditargetkan, termasuk hal yang ditunda atau dikecualikan. |
| 3. [Specs](docs/specs/) | Bagaimana kita membuktikan bahwa setiap fitur dalam cakupan berperilaku sesuai harapan? | Kontrak API, masukan dan keluaran, perubahan status, kondisi kesalahan, serta kriteria penerimaan yang bisa diuji. |

Setiap keputusan dalam scope mengacu pada temuan di plan. Setiap spesifikasi mengacu pada fitur dalam scope dan mencantumkan fungsi atau pengujian TailRTC yang menjadi rujukan. Jika perilaku Blood sengaja berbeda, catat perbedaan dan alasannya di spesifikasi.

## Sumber acuan

Folder [tailrtc/](tailrtc/) menyimpan salinan kode C dari commit tersebut. Salinan ini dipertahankan tanpa perubahan agar dokumentasi dan pengujian memiliki acuan yang sama.

| Referensi | Yang bisa ditelusuri |
| --- | --- |
| [README TailRTC](tailrtc/README.md) | Tujuan mesin WebRTC, fitur, dan batasan desain aslinya. |
| [API publik C](tailrtc/include/tailrtc.h) | Konfigurasi, siklus hidup sesi, fungsi publik, dan callback. |
| [Implementasi C](tailrtc/src/) | Alur koneksi, pemrosesan paket, pengiriman media, dan DataChannel. |
| [Pengujian C](tailrtc/tests/) | Contoh masukan, kasus batas, dan perilaku yang diperiksa oleh proyek asal. |
| [Konfigurasi build](tailrtc/CMakeLists.txt) | Berkas yang dikompilasi, dependensi, dan pilihan untuk tiap platform. |

## Prototipe Blood

[rtp_rtcp.blood](rtp_rtcp.blood) mengadaptasi perhitungan panjang header RTP dan batas jeda pemutaran dari [`src/rtp_rtcp.c` karya Lewis Orton](tailrtc/src/rtp_rtcp.c#L23). [main.blood](main.blood) menjalankan demo kecil dari fungsi tersebut. Prototipe ini belum dapat membuka sesi WebRTC atau mengirim media. API dan hasil pengujiannya belum menetapkan cakupan bloodrtc.

Untuk memeriksa prototipe dari direktori `library/rtc` dengan Blood 0.0.23, jalankan perintah berikut.

```sh
blood check
blood test
blood run
```

Perintah tersebut hanya memeriksa dan menjalankan kode Blood. Pengujian C memiliki [petunjuk tersendiri](tailrtc/README.md).

## Lisensi dan atribusi

TailRTC merupakan bagian dari TailRemote karya Lewis Orton dan menggunakan [GNU AGPL-3.0](LICENSE). Lihat juga [pemberitahuan lisensi pihak ketiga](THIRD_PARTY_LICENSES.md) dari repositori asal.
