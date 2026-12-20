import os
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402  (also puts scripts/ on sys.path)
import png_io  # noqa: E402
from png_io import PngError  # noqa: E402


def decode(data):
    return png_io.decode_png(data)


class RoundTrip(unittest.TestCase):
    def test_rgba_round_trip(self):
        px = fx.pattern_bytes(5 * 3 * 4)
        img = decode(png_io.encode_png(5, 3, px))
        self.assertEqual((img.width, img.height, img.rgba), (5, 3, px))

    def test_rgb_write_reads_back_opaque(self):
        rgb = fx.pattern_bytes(4 * 2 * 3)
        img = decode(png_io.encode_png(4, 2, rgb, channels=3))
        self.assertEqual(img.rgba[0::4], rgb[0::3])
        self.assertEqual(img.rgba[3::4], b"\xff" * 8)

    def test_writer_is_deterministic(self):
        px = fx.pattern_bytes(9 * 9 * 4)
        self.assertEqual(png_io.encode_png(9, 9, px), png_io.encode_png(9, 9, px))

    def test_write_png_file_round_trip(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "a.png")
            fx.save(path, 2, 2, bytes(range(16)))
            self.assertEqual(png_io.read_png(path).rgba, bytes(range(16)))

    def test_writer_rejects_wrong_buffer_length(self):
        with self.assertRaises(PngError) as cm:
            png_io.encode_png(2, 2, b"\x00" * 15)
        self.assertIn("expected 16", str(cm.exception))

    def test_writer_rejects_bad_size_and_channels(self):
        with self.assertRaises(PngError):
            png_io.encode_png(0, 2, b"")
        with self.assertRaises(PngError):
            png_io.encode_png(1, 1, b"\x00\x00", channels=2)


class ColourTypes(unittest.TestCase):
    def test_grey(self):
        img = decode(fx.build_png(3, 1, 0, [bytes([0, 100, 200])]))
        self.assertEqual(img.rgba, bytes([0, 0, 0, 255, 100, 100, 100, 255, 200, 200, 200, 255]))

    def test_grey_alpha(self):
        img = decode(fx.build_png(2, 1, 4, [bytes([10, 20, 30, 40])]))
        self.assertEqual(img.rgba, bytes([10, 10, 10, 20, 30, 30, 30, 40]))
        self.assertTrue(img.source_had_alpha)

    def test_palette_with_trns(self):
        plte = bytes([255, 0, 0, 0, 255, 0, 0, 0, 255])
        img = decode(fx.build_png(3, 1, 3, [bytes([0, 1, 2])], palette=plte, trns=bytes([128, 0])))
        self.assertEqual(img.rgba, bytes([255, 0, 0, 128, 0, 255, 0, 0, 0, 0, 255, 255]))

    def test_palette_without_trns_is_opaque(self):
        img = decode(fx.build_png(1, 1, 3, [bytes([1])], palette=bytes([1, 2, 3, 4, 5, 6])))
        self.assertEqual(img.rgba, bytes([4, 5, 6, 255]))

    def test_palette_index_outside_palette(self):
        with self.assertRaises(PngError) as cm:
            decode(fx.build_png(1, 1, 3, [bytes([5])], palette=bytes([1, 2, 3])))
        self.assertIn("palette", str(cm.exception))

    def test_palette_png_without_plte(self):
        with self.assertRaises(PngError):
            decode(fx.build_png(1, 1, 3, [bytes([0])]))

    def test_colour_key_transparency(self):
        grey = decode(fx.build_png(2, 1, 0, [bytes([100, 7])], trns=struct.pack(">H", 100)))
        self.assertEqual(grey.rgba[3::4], bytes([0, 255]))
        rgb = decode(fx.build_png(2, 1, 2, [bytes([1, 2, 3, 4, 5, 6])], trns=struct.pack(">HHH", 1, 2, 3)))
        self.assertEqual(rgb.rgba[3::4], bytes([0, 255]))

    def test_rgba_passthrough_and_ancillary_chunks_ignored(self):
        px = fx.pattern_bytes(3 * 2 * 4)
        rows = [px[0:12], px[12:24]]
        extras = [fx.chunk(b"gAMA", struct.pack(">I", 45455)), fx.chunk(b"tEXt", b"Comment\x00hello")]
        self.assertEqual(decode(fx.build_png(3, 2, 6, rows, before_idat=extras)).rgba, px)

    def test_multiple_idat_chunks(self):
        px = fx.pattern_bytes(8 * 8 * 4)
        rows = [px[y * 32:(y + 1) * 32] for y in range(8)]
        self.assertEqual(decode(fx.build_png(8, 8, 6, rows, idat_parts=5)).rgba, px)


class Filters(unittest.TestCase):
    def _check(self, color_type, channels):
        w, h = 7, 5
        raw = fx.pattern_bytes(w * h * channels, seed=channels)
        rows = [raw[y * w * channels:(y + 1) * w * channels] for y in range(h)]
        reference = decode(fx.build_png(w, h, color_type, rows, filter_types=[0]))
        for ft in range(5):
            with self.subTest(filter=ft, colour_type=color_type):
                got = decode(fx.build_png(w, h, color_type, rows, filter_types=[ft]))
                self.assertEqual(got.rgba, reference.rgba)
        mixed = decode(fx.build_png(w, h, color_type, rows, filter_types=[0, 1, 2, 3, 4]))
        self.assertEqual(mixed.rgba, reference.rgba)

    def test_all_five_filters_rgba(self):
        self._check(6, 4)

    def test_all_five_filters_rgb(self):
        self._check(2, 3)

    def test_all_five_filters_grey(self):
        self._check(0, 1)

    def test_rgba_filters_match_the_original_pixels(self):
        raw = fx.pattern_bytes(7 * 5 * 4)
        rows = [raw[y * 28:(y + 1) * 28] for y in range(5)]
        self.assertEqual(decode(fx.build_png(7, 5, 6, rows, filter_types=[4, 3, 2, 1, 0])).rgba, raw)

    def test_invalid_filter_type(self):
        data = png_io.encode_png(1, 1, b"\x01\x02\x03\x04")
        # rebuild with filter byte 9 inside a valid zlib stream
        import zlib
        bad = (fx.SIGNATURE + fx.chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)) +
               fx.chunk(b"IDAT", zlib.compress(b"\x09\x01\x02\x03\x04")) + fx.chunk(b"IEND", b""))
        with self.assertRaises(PngError) as cm:
            decode(bad)
        self.assertIn("filter", str(cm.exception))
        self.assertTrue(data)


class Errors(unittest.TestCase):
    def setUp(self):
        self.valid = png_io.encode_png(4, 4, fx.pattern_bytes(64))

    def test_interlaced_png(self):
        data = fx.build_png(2, 2, 6, [bytes(8), bytes(8)], interlace=1)
        with self.assertRaises(PngError) as cm:
            decode(data)
        self.assertIn("interlaced (Adam7)", str(cm.exception))

    def test_16_bit_png(self):
        with self.assertRaises(PngError) as cm:
            decode(fx.build_png(1, 1, 6, [bytes(4)], bit_depth=16))
        self.assertIn("16-bit", str(cm.exception))

    def test_low_bit_depth(self):
        with self.assertRaises(PngError) as cm:
            decode(fx.build_png(1, 1, 0, [bytes(1)], bit_depth=4))
        self.assertIn("bit depth 4", str(cm.exception))

    def test_bad_crc(self):
        data = bytearray(self.valid)
        data[8 + 25 + 8] ^= 0xFF  # first byte of the IDAT body
        with self.assertRaises(PngError) as cm:
            decode(bytes(data))
        self.assertIn("corrupt: CRC in IDAT", str(cm.exception))

    def test_not_a_png_jpeg_hint(self):
        with self.assertRaises(PngError) as cm:
            decode(b"\xff\xd8\xff\xe0" + bytes(40))
        self.assertIn("convert JPEG/WebP to PNG first", str(cm.exception))
        self.assertIn("JPEG", str(cm.exception))

    def test_not_a_png_webp_and_empty(self):
        with self.assertRaises(PngError) as cm:
            decode(b"RIFF\x00\x00\x00\x00WEBPVP8 " + bytes(20))
        self.assertIn("WebP", str(cm.exception))
        with self.assertRaises(PngError) as cm:
            decode(b"")
        self.assertIn("empty", str(cm.exception))

    def test_truncated_file(self):
        for cut in (20, len(self.valid) - 20, len(self.valid) - 12):
            with self.subTest(cut=cut):
                with self.assertRaises(PngError) as cm:
                    decode(self.valid[:cut])
                self.assertIn("truncated", str(cm.exception))

    def test_image_data_shorter_than_header(self):
        data = fx.build_png(2, 5, 6, [bytes(8), bytes(8)])
        with self.assertRaises(PngError) as cm:
            decode(data)
        self.assertIn("shorter", str(cm.exception))

    def test_too_large_dimension(self):
        with self.assertRaises(PngError) as cm:
            decode(fx.header_only_png(20000, 10))
        self.assertIn("too large", str(cm.exception))

    def test_missing_file(self):
        with self.assertRaises(PngError):
            png_io.read_png(os.path.join(tempfile.gettempdir(), "definitely_missing_ui_forger.png"))

    def test_header_info_reads_unsupported_files(self):
        info = png_io.parse_png_info(fx.header_only_png(10, 20, bit_depth=16, interlace=1))
        self.assertEqual((info.width, info.height, info.bit_depth, info.interlace), (10, 20, 16, 1))
        self.assertFalse(info.decodable)


if __name__ == "__main__":
    unittest.main()
