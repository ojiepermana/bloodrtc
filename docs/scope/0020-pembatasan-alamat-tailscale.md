# 0020. Pembatasan alamat Tailscale · done · GA

[Indeks scope](index.md) · Jangkauan jaringan · Fase 7. Jaringan

Aplikasi dapat memilih mode `tailscale_only` sebelum negosiasi. Cakupannya meliputi alamat peer dalam `100.64.0.0/10`, padanannya dalam IPv6 dan `fd7a:115c:a1e0::/48`. Aplikasi tetap memilih IP lokal yang diumumkan.

**Done when:** Pembatasan mencakup kandidat remote, pemeriksaan keluar, datagram masuk dan migrasi. Alamat di luar rentang tidak menjadi peer dalam mode terbatas. Mode biasa tetap mendukung LAN dan loopback.

## Tahapan

* [x] Rancang (spec) · `/architect Pembatasan alamat Tailscale`
* [x] Kembangkan · `/develop Pembatasan alamat Tailscale`
    * [x] Batasi alamat peer termasuk IPv4 terpetakan sesuai opsi aplikasi. Pertahankan pilihan alamat lokal serta dukungan LAN dan loopback dalam mode biasa. (AC-1, AC-4)
    * [x] Saring kandidat, pemeriksaan, datagram masuk dan migrasi agar alamat terlarang tidak menerima balasan. (AC-2, AC-3)
    * [x] Pertahankan filter saat daftar calon kosong dan tolak identitas yang salah meski alamat diizinkan. (AC-3, AC-4)
* [x] Verifikasi · `/check verify Pembatasan alamat Tailscale`
* [x] Uji · `/test Pembatasan alamat Tailscale`
* [x] Tinjau secara independen · `/check review Pembatasan alamat Tailscale`
* [x] Dokumentasikan · `/document Pembatasan alamat Tailscale`

[Panduan aplikasi](../panduan-rtc.md#membatasi-alamat-peer) · [Verifikasi](0020-pembatasan-alamat-tailscale/development-report.md) · [Ulasan](0020-pembatasan-alamat-tailscale/review-report.md) · [Pengujian](0020-pembatasan-alamat-tailscale/test-report.md)

[Spesifikasi 0020](../specs/0020-pembatasan-alamat-tailscale.md)

[Sebelumnya 0019. Migrasi alamat peer](0019-migrasi-alamat-peer.md) · [Berikutnya 0021. Renegosiasi dalam sesi aktif](0021-renegosiasi-dalam-sesi-aktif.md)
