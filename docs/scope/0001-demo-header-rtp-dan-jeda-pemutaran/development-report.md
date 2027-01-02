# 0001 · Verifikasi demo Blood

**Lulus.** Pada macOS 27.3.1 arm64 dengan Blood 0.0.23, demo menampilkan satu baris berikut. Keluaran `blood run` dan biner rilis sama hingga karakter akhir baris. Keduanya keluar dengan kode 0 dan tidak menulis ke stderr.

```text
streamlyrtc demo: RTP header with playout delay = 20 bytes, max delay at 20 ms RTT = 100 ms
```

Kode yang diperiksa pada `14f8c74` identik dengan `05890a0`. Penghitungan memakai parameter [program utama](../../../main.blood#L4). ID 5 mengaktifkan satu ekstensi. Pada RTT 20 ms, nilai maksimum 10 dalam satuan 10 ms menghasilkan 100 ms.

| Perintah dari akar repositori | Hasil | Kode keluar |
| --- | --- | --- |
| `blood check` | `ok: check` | 0 |
| `blood lint` | 0 temuan | 0 |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 3 dijalankan, 3 lulus, 0 dilewati | 0 |
| `blood run` | Sesuai dengan keluaran di atas | 0 |
| `work=$(mktemp -d) && blood build --release -o "$work/streamlyrtc" && "$work/streamlyrtc"` | Biner dibuat di direktori sementara dan menghasilkan keluaran yang sama | 0 |

Subagent `developer01` menjalankan empat perintah pertama. Metadata Codex mengonfirmasi `gpt-6.2-sol` dengan upaya `medium`. Koordinator mengulangi pemeriksaan, menjalankan biner rilis dan memeriksa fungsi secara terpisah.

## Masukan di luar contoh CLI

Seluruh **65.536** pasangan ID memberikan ukuran yang benar. Seluruh **25** pasangan batas menghasilkan dua bidang 12 bit yang benar. Untuk **12** sampel RTT, nilai awal `0x1008` (4104) memuat minimum 1 dan maksimum 8. Hasil di bawah adalah nilai gabungan tanpa konversi ke milidetik.

| RTT dalam ms | Nilai yang diharapkan dan teramati untuk tiap sampel |
| --- | --- |
| `NaN`, −1, 0 | 4104 |
| 1,5 dan 2,999 | 0 |
| 3, 8 dan 14,999 | 2 |
| 15 dan 19,999 | 4104 |
| 20 dan 45 | 10 |

## Cara mengulang

Blok ini selesai dengan kode 0. Jalankan dari akar repositori dengan Python 3 dan Blood. Salinan sementara memakai fungsi asli dan program pemanggil khusus. Berkas proyek tetap utuh. Kriteria pembanding ada di [acuan pemeriksaan](architecture-report.md).

```sh
python3 -I - <<'PY'
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory

with TemporaryDirectory() as tmp:
    for name in ("package.blood", "rtp_rtcp.blood"):
        dest = Path(tmp, name)
        dest.write_bytes(Path(name).read_bytes())
        assert dest.read_bytes() == Path(name).read_bytes()
    Path(tmp, "main.blood").write_text(r"""namespace streamlyrtc

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    let checked: u64 = 0
    let ids: u64 = 256
    for a in 0..ids {
        for b in 0..ids {
            let x = a > 0 && a < 15
            let y = b > 0 && b < 15
            let want: u64 = if x && y { 24 } else if x || y { 20 } else { 12 }
            if rtp_sender_header_len(a.to_u8(), b.to_u8()) == want {
                checked = checked + 1
            }
        }
    }
    std.sys.Stdio.write_out("header $checked\n")?

    let bounds: [u32; 5] = [0, 1, 0xFFF, 0x1000, 0xFFFFFFFF]
    let packed: u64 = 0
    for lo in bounds {
        for hi in bounds {
            if pack_playout_delay(lo, hi) == (lo % 4096) * 4096 + (hi % 4096) {
                packed = packed + 1
            }
        }
    }
    std.sys.Stdio.write_out("packed $packed\n")?

    let samples = [std.f64.NAN, -1.0, 0.0, 1.5, 2.999, 3.0, 8.0, 14.999, 15.0, 19.999, 20.0, 45.0]
    for rtt in samples {
        let value = update_playout_delay(0x1008, rtt)
        std.sys.Stdio.write_out("$value\n")?
    }
}
""")
    result = run(["blood", "run"], cwd=tmp, capture_output=True, text=True)
    print(result.stdout, end="")
    if result.stderr:
        print(result.stderr)
    result.check_returncode()
    assert not result.stderr
    assert result.stdout.splitlines() == [
        "header 65536", "packed 25", "4104", "4104", "4104",
        "0", "0", "2", "2", "2", "4104", "4104", "10", "10"]
PY
```
