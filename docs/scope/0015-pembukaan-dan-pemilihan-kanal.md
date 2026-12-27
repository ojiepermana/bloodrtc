# 0015. Pembukaan dan pemilihan kanal · done

[Indeks scope](index.md) · DataChannel · Fase 6. Pesan

Peer menawarkan DataChannel dalam SDP awal. Koneksi transport, pembentukan asosiasi pesan SCTP di atas DTLS dan pembukaan kanal lewat DCEP punya status terpisah. Aplikasi menerima label ketika peer membuka kanal.

**Done when:** Kanal pertama selain `mouse` dapat dipakai untuk membalas, dan `input` mendapat prioritas saat terbuka. `mouse` saja dapat memasok input tanpa membuka jalur balasan publik. Penutupan atau pembatalan asosiasi terlihat terpisah dari status media.

## Tahapan

* [x] Rancang (spec) · `/architect Pembukaan dan pemilihan kanal`
* [x] Kembangkan · `/develop Pembukaan dan pemilihan kanal`
    * [x] Bentuk asosiasi SCTP pada kedua peran DTLS dan pulihkan kehilangan saat pembentukan. (AC-1)
    * [x] Konfirmasi pembukaan kanal sekali dan pilih kanal balasan dengan prioritas untuk input. (AC-2, AC-3)
    * [x] Tolak pembukaan yang cacat dan akhiri asosiasi data tanpa menghentikan media yang sehat. (AC-2, AC-4)
* [x] Verifikasi · `/check verify Pembukaan dan pemilihan kanal`
* [x] Uji · `/test Pembukaan dan pemilihan kanal`

[Spesifikasi 0015](../specs/0015-pembukaan-dan-pemilihan-kanal.md) · [Kanal](../../datachannel.blood) · [Asosiasi](../../native/sctp.c) · [Verifikasi](0015-pembukaan-dan-pemilihan-kanal/development-report.md) · [Ulasan](0015-pembukaan-dan-pemilihan-kanal/review-report.md) · [Hasil uji](0015-pembukaan-dan-pemilihan-kanal/test-report.md)

## Batas kanal

* Satu asosiasi dapat menerima beberapa kanal. Pemilihan aliran secara bebas untuk setiap balasan berada di luar kemampuan publik acuan.
* Pembentukan asosiasi mencakup kedua peran DTLS, validasi asal dan integritas paket serta pemulihan bila pertukaran awal terputus sementara. Konfirmasi pesan interaktif pada `input` dan `mouse` mendapat prioritas.
* Label disampaikan sewaktu pembukaan. Aplikasi menerima isi pesan tanpa jaminan label, ID aliran atau jenis muatan pada setiap pemberitahuan. Makna byte seperti gerakan mouse atau isi papan klip ditentukan oleh aplikasi.
* Dukungan pesan besar mencakup pemecahan dan perakitan kembali. Pengurutan pesan utuh lintas aliran tidak membuktikan dukungan untuk beberapa rangkaian fragmen yang saling berselang.

[Sebelumnya 0014. Jam media dan jeda pemutaran](0014-jam-media-dan-jeda-pemutaran.md) · [Berikutnya 0016. Pesan teks dan biner](0016-pesan-teks-dan-biner.md)
