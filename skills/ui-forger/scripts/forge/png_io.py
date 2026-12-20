#!/usr/bin/env python3
"""png_io - a minimal, dependency-free PNG reader and writer (Python standard library only).

Reader  : read_png(path) / decode_png(data) -> PngImage (always 8-bit RGBA, row-major).
Writer  : write_png(path, w, h, pixels, channels=4) / encode_png(...) -> bytes.
Header  : read_png_info(path) / parse_png_info(data) -> PngInfo (IHDR only, no pixel decoding).

Supported input : non-interlaced, 8-bit PNG, colour types 0 (grey), 2 (RGB), 3 (palette, tRNS applied),
                  4 (grey+alpha), 6 (RGBA); all five scanline filters; several IDAT chunks.
Rejected clearly: interlaced (Adam7), 16-bit and 1/2/4-bit PNG, corrupt CRC, truncated files, and files
                  that are not PNG at all (the message says "convert JPEG/WebP to PNG first").
Ignored         : ancillary chunks (gAMA, iCCP, sRGB, pHYs, text...). Colour profiles are NOT applied.
Writer output is deterministic: the same pixels always give the same bytes (filter 0, zlib level 9,
only IHDR + IDAT + IEND chunks, so no timestamps or metadata).
Limits          : width/height <= 16384, decoded RGBA <= 256 MiB. Pure Python, so large images are slow.
"""
from __future__ import annotations

import struct
import sys
import zlib
from dataclasses import dataclass

__all__ = [
    "PngError", "PngInfo", "PngImage", "read_png", "decode_png", "read_png_info", "parse_png_info",
    "write_png", "encode_png", "make_chunk", "configure_utf8_streams",
    "MAX_DIMENSION", "MAX_DECODED_BYTES",
]

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
MAX_DIMENSION = 16384
MAX_DECODED_BYTES = 256 * 1024 * 1024
_SUPPORTED_COLOR_TYPES = (0, 2, 3, 4, 6)
_CHANNELS = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}


class PngError(ValueError):
    """Raised for any PNG that cannot be read or written; the message is short and user-facing."""


@dataclass(frozen=True)
class PngInfo:
    """Fields of the IHDR chunk."""
    width: int
    height: int
    bit_depth: int
    color_type: int
    interlace: int

    @property
    def decodable(self) -> bool:
        """True when decode_png can read this PNG (8-bit, not interlaced, known colour type)."""
        return self.bit_depth == 8 and self.interlace == 0 and self.color_type in _SUPPORTED_COLOR_TYPES


@dataclass(frozen=True)
class PngImage:
    """A decoded image: rgba holds width*height*4 bytes, row-major, straight (non-premultiplied) alpha."""
    width: int
    height: int
    rgba: bytes
    source_color_type: int = 6
    source_had_alpha: bool = True


def configure_utf8_streams() -> None:
    """Make stdout/stderr UTF-8 (needed on Windows consoles). Silently ignored when not supported."""
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8")  # type: ignore[attr-defined]
        except (AttributeError, ValueError, OSError):
            pass


# ----------------------------------------------------------------------------------------------- chunks

def make_chunk(ctype: bytes, body: bytes) -> bytes:
    """Build one PNG chunk (length, type, body, CRC)."""
    return struct.pack(">I", len(body)) + ctype + body + struct.pack(">I", zlib.crc32(ctype + body) & 0xFFFFFFFF)


def _sniff(data: bytes) -> str:
    if not data:
        return "file is empty"
    if data[:3] == b"\xff\xd8\xff":
        return "looks like a JPEG"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "looks like a WebP"
    if data[:4] == b"GIF8":
        return "looks like a GIF"
    if data[:2] == b"BM":
        return "looks like a BMP"
    return "bad PNG signature"


def _check_signature(data: bytes) -> None:
    if data[:8] != PNG_SIGNATURE:
        raise PngError(f"not a PNG file ({_sniff(data)}); convert JPEG/WebP to PNG first")


def _read_chunk(data: bytes, pos: int) -> tuple[bytes, bytes, int]:
    """Return (type, body, next_pos) for the chunk at pos; verifies bounds and CRC."""
    if pos + 8 > len(data):
        raise PngError("truncated: file ends before the IEND chunk")
    (length,) = struct.unpack(">I", data[pos:pos + 4])
    ctype = data[pos + 4:pos + 8]
    name = ctype.decode("latin-1")
    end = pos + 8 + length + 4
    if end > len(data):
        raise PngError(f"truncated: chunk {name} is cut off")
    body = data[pos + 8:pos + 8 + length]
    (crc,) = struct.unpack(">I", data[end - 4:end])
    if zlib.crc32(ctype + body) & 0xFFFFFFFF != crc:
        raise PngError(f"corrupt: CRC in {name}")
    return ctype, body, end


def parse_png_info(data: bytes) -> PngInfo:
    """Parse the signature and IHDR only. Does not reject unsupported-but-valid PNGs (see PngInfo.decodable)."""
    _check_signature(data)
    ctype, body, _ = _read_chunk(data, 8)
    if ctype != b"IHDR":
        raise PngError("corrupt: first chunk is not IHDR")
    if len(body) != 13:
        raise PngError("corrupt: IHDR has the wrong length")
    width, height, bit_depth, color_type, comp, filt, interlace = struct.unpack(">IIBBBBB", body)
    if width == 0 or height == 0:
        raise PngError("corrupt: zero image dimension")
    if color_type not in _SUPPORTED_COLOR_TYPES:
        raise PngError(f"corrupt: invalid colour type {color_type}")
    if comp != 0 or filt != 0 or interlace not in (0, 1):
        raise PngError("corrupt: invalid IHDR method fields")
    return PngInfo(width, height, bit_depth, color_type, interlace)


def _read_file(path: str) -> bytes:
    try:
        with open(path, "rb") as handle:
            return handle.read()
    except OSError as exc:
        raise PngError(f"cannot read {path}: {exc.strerror or exc}") from exc


def read_png_info(path: str) -> PngInfo:
    """Read only the PNG header of a file (fast, no pixel decoding, pixel data is not validated)."""
    return parse_png_info(_read_file(path))


# --------------------------------------------------------------------------------------------- decoding

def _check_supported(info: PngInfo) -> None:
    if info.width > MAX_DIMENSION or info.height > MAX_DIMENSION:
        raise PngError(f"too large: {info.width}x{info.height} exceeds the {MAX_DIMENSION} px limit")
    if info.bit_depth == 16:
        raise PngError("unsupported: 16-bit PNG (re-export as 8-bit PNG)")
    if info.bit_depth != 8:
        raise PngError(f"unsupported: bit depth {info.bit_depth} (re-export as 8-bit PNG)")
    if info.interlace == 1:
        raise PngError("unsupported: interlaced (Adam7) PNG (re-export without interlacing)")
    if info.width * info.height * 4 > MAX_DECODED_BYTES:
        raise PngError("too large: decoded image would exceed 256 MiB")


def _unfilter(data: bytes, width: int, height: int, bpp: int) -> bytearray:
    stride = width * bpp
    out = bytearray(stride * height)
    prev = bytearray(stride)
    pos = 0
    for y in range(height):
        ftype = data[pos]
        pos += 1
        row = bytearray(data[pos:pos + stride])
        pos += stride
        if ftype == 0:
            pass
        elif ftype == 1:  # Sub
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 255
        elif ftype == 2:  # Up
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 255
        elif ftype == 3:  # Average
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 255
        elif ftype == 4:  # Paeth
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (row[i] + pred) & 255
        else:
            raise PngError(f"corrupt: invalid filter type {ftype} in scanline {y}")
        out[y * stride:(y + 1) * stride] = row
        prev = row
    return out


def _to_rgba(raw: bytearray, info: PngInfo, palette: bytes | None, trns: bytes | None) -> tuple[bytes, bool]:
    """Expand unfiltered samples to RGBA. Returns (rgba, source_had_alpha)."""
    n = info.width * info.height
    out = bytearray(n * 4)
    ct = info.color_type
    had_alpha = ct in (4, 6)
    if ct == 6:
        return bytes(raw), True
    if ct == 2:
        out[0::4], out[1::4], out[2::4] = raw[0::3], raw[1::3], raw[2::3]
        out[3::4] = b"\xff" * n
        if trns is not None and len(trns) >= 6:
            key = tuple(struct.unpack(">HHH", trns[:6]))
            if all(v < 256 for v in key):
                kb = bytes(key)
                for i in range(n):
                    if raw[i * 3:i * 3 + 3] == kb:
                        out[i * 4 + 3] = 0
                had_alpha = True
    elif ct == 0:
        out[0::4] = out[1::4] = out[2::4] = raw
        out[3::4] = b"\xff" * n
        if trns is not None and len(trns) >= 2:
            (key,) = struct.unpack(">H", trns[:2])
            if key < 256:
                for i in range(n):
                    if raw[i] == key:
                        out[i * 4 + 3] = 0
                had_alpha = True
    elif ct == 4:
        grey, alpha = raw[0::2], raw[1::2]
        out[0::4] = out[1::4] = out[2::4] = grey
        out[3::4] = alpha
    elif ct == 3:
        assert palette is not None
        count = len(palette) // 3
        alphas = list(trns[:count]) if trns else []
        alphas += [255] * (count - len(alphas))
        table = [palette[i * 3:i * 3 + 3] + bytes([alphas[i]]) for i in range(count)]
        try:
            out[:] = b"".join([table[i] for i in raw])
        except IndexError:
            raise PngError("corrupt: palette index outside the palette") from None
        had_alpha = bool(trns)
    return bytes(out), had_alpha


def decode_png(data: bytes) -> PngImage:
    """Decode PNG file contents into an 8-bit RGBA PngImage, or raise PngError."""
    info = parse_png_info(data)
    _check_supported(info)
    pos = 8
    palette: bytes | None = None
    trns: bytes | None = None
    idat: list[bytes] = []
    seen_end = False
    while not seen_end:
        ctype, body, pos = _read_chunk(data, pos)
        if ctype == b"PLTE":
            if len(body) % 3 or not 3 <= len(body) <= 768:
                raise PngError("corrupt: invalid PLTE chunk")
            palette = body
        elif ctype == b"tRNS":
            trns = body
        elif ctype == b"IDAT":
            idat.append(body)
        elif ctype == b"IEND":
            seen_end = True
    if not idat:
        raise PngError("corrupt: no IDAT chunk")
    if info.color_type == 3 and palette is None:
        raise PngError("corrupt: palette PNG without PLTE chunk")
    bpp = _CHANNELS[info.color_type]
    expected = (info.width * bpp + 1) * info.height
    decomp = zlib.decompressobj()
    try:
        raw = decomp.decompress(b"".join(idat), expected + 1)
    except zlib.error as exc:
        raise PngError(f"corrupt: cannot inflate IDAT ({exc})") from exc
    if len(raw) < expected:
        raise PngError("truncated: image data is shorter than the header promises")
    if len(raw) > expected:
        raise PngError("corrupt: image data is longer than the header promises")
    samples = _unfilter(raw, info.width, info.height, bpp)
    rgba, had_alpha = _to_rgba(samples, info, palette, trns)
    return PngImage(info.width, info.height, rgba, info.color_type, had_alpha)


def read_png(path: str) -> PngImage:
    """Read a PNG file into an 8-bit RGBA PngImage. Raises PngError with a short message on any problem."""
    return decode_png(_read_file(path))


# --------------------------------------------------------------------------------------------- encoding

def encode_png(width: int, height: int, pixels: bytes, channels: int = 4) -> bytes:
    """Encode raw 8-bit pixels (channels=4 RGBA or 3 RGB) as a deterministic PNG (filter 0, zlib level 9)."""
    if channels not in (3, 4):
        raise PngError("channels must be 3 (RGB) or 4 (RGBA)")
    if not (1 <= width <= MAX_DIMENSION and 1 <= height <= MAX_DIMENSION):
        raise PngError(f"invalid size {width}x{height} (allowed 1..{MAX_DIMENSION})")
    stride = width * channels
    if len(pixels) != stride * height:
        raise PngError(f"pixel buffer has {len(pixels)} bytes, expected {stride * height} for {width}x{height}x{channels}")
    rows = [b"\x00" + bytes(pixels[y * stride:(y + 1) * stride]) for y in range(height)]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6 if channels == 4 else 2, 0, 0, 0)
    return (PNG_SIGNATURE + make_chunk(b"IHDR", ihdr) +
            make_chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + make_chunk(b"IEND", b""))


def write_png(path: str, width: int, height: int, pixels: bytes, channels: int = 4) -> None:
    """Write pixels to path as a PNG (see encode_png). The parent folder must already exist."""
    blob = encode_png(width, height, pixels, channels)
    with open(path, "wb") as handle:
        handle.write(blob)
