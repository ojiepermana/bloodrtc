"""Encode a known 10-bit picture or decode the receiver's two RTP payloads."""
from fractions import Fraction
from pathlib import Path
import sys

import av


def encode():
    encoder = av.CodecContext.create("libx265", "w")
    encoder.width, encoder.height = 128, 96
    encoder.pix_fmt = "yuv420p10le"
    encoder.time_base = Fraction(1, 30)
    encoder.options = {"x265-params": "log-level=error:repeat-headers=1:info=0:qp=1:pools=none"}
    picture = av.VideoFrame(128, 96, encoder.pix_fmt)
    for plane, value in zip(picture.planes, [513, 512, 512]):
        plane.update(value.to_bytes(2, "little") * (plane.buffer_size // 2))
    stream = b"".join(bytes(p) for p in encoder.encode(picture) + encoder.encode(None))
    Path("source.hevc").write_bytes(stream)


def decode():
    ap = Path("params.rtp").read_bytes()
    image = Path("image.rtp").read_bytes()
    assert ap[:2] == b"\x60\x01"
    pos = 2
    units = []
    for expected in (32, 33, 34):
        size = int.from_bytes(ap[pos:pos + 2], "big")
        pos += 2
        unit = ap[pos:pos + size]
        assert len(unit) == size and unit[0] >> 1 == expected
        units.append(unit)
        pos += size
    assert pos == len(ap) and image[0] >> 1 in (19, 20)
    units.append(image)
    received = b"".join(b"\x00\x00\x00\x01" + u for u in units)
    decoder = av.CodecContext.create("hevc", "r")
    picture, = decoder.decode(av.Packet(received)) + decoder.decode(None)
    y = int.from_bytes(bytes(picture.planes[0])[:2], "little")
    print(f"PT 110, {decoder.profile}, {picture.format.name}, {picture.width}x{picture.height}, Y={y}")
    assert decoder.profile == "Main 10" and picture.format.name == "yuv420p10le"
    assert (picture.width, picture.height, y) == (128, 96, 513)


if __name__ == "__main__":
    {"encode": encode, "decode": decode}[sys.argv[1]]()
