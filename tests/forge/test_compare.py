import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import compare  # noqa: E402
import png_io  # noqa: E402
import slice_ui  # noqa: E402

INS4 = ["--left", "4", "--right", "4", "--top", "4", "--bottom", "4"]


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = self._tmp.name
        self.addCleanup(self._tmp.cleanup)
        self.button = fx.save(os.path.join(self.tmp, "button.png"), 24, 24, fx.button())
        self.sliced = os.path.join(self.tmp, "sliced")
        code, _o, err = fx.run_cli(slice_ui.main, [self.button, "--out", self.sliced, *INS4])
        self.assertEqual(code, 0, err)

    def cmp(self, *extra, out=None):
        out = out or os.path.join(self.tmp, "cmp")
        return fx.run_cli(compare.main, [self.sliced, "--out", out, *extra]), out

    def report(self, out):
        with open(os.path.join(out, "compare.json"), "rb") as handle:
            return json.loads(handle.read().decode("utf-8"))


class Native(Base):
    def test_native_rebuild_is_exact(self):
        (code, o, err), out = self.cmp()
        self.assertEqual(code, 0, err)
        r = self.report(out)
        self.assertEqual(r["native_rebuild"]["max_abs_diff"], 0)
        self.assertTrue(r["native_rebuild"]["ok"])
        self.assertIn("max abs diff 0 (ok)", o)
        self.assertNotIn("diff_native.png", os.listdir(out))

    def test_default_sizes_are_written_with_right_dimensions(self):
        _res, out = self.cmp()
        for name, dims in (("stretch_48x24.png", (48, 24)), ("stretch_24x48.png", (24, 48)),
                           ("stretch_72x72.png", (72, 72))):
            img = png_io.read_png(os.path.join(out, name))
            self.assertEqual((img.width, img.height), dims)
        self.assertTrue(self.report(out)["ok"])

    def test_json_report_keys(self):
        _res, out = self.cmp()
        r = self.report(out)
        for key in ("schema_version", "tool_version", "native_rebuild", "sizes", "thresholds", "failures", "ok",
                    "not_checked"):
            self.assertIn(key, r)
        size = r["sizes"][0]
        for key in ("corners", "regions", "alpha_halo", "reference", "ok"):
            self.assertIn(key, size)
        self.assertIsNone(size["reference"])

    def test_corners_stay_identical_and_zones_uniform(self):
        _res, out = self.cmp("--scales", "3x2", "1.5x1")
        for s in self.report(out)["sizes"]:
            self.assertEqual(s["corners"], {"max_abs_diff": 0, "ok": True})
            self.assertTrue(all(z["ok"] for z in s["regions"].values()))

    def test_corrupted_piece_is_detected(self):
        piece = os.path.join(self.sliced, "pieces", "button-center.png")
        fx.save(piece, 16, 16, fx.solid(16, 16, (255, 0, 255, 255)))
        (code, _o, err), out = self.cmp("--strict")
        self.assertEqual(code, 2)
        self.assertIn("native rebuild differs", err)
        r = self.report(out)
        self.assertGreater(r["native_rebuild"]["max_abs_diff"], 0)
        self.assertIn("diff_native.png", os.listdir(out))

    def test_piece_with_wrong_size_is_an_input_error(self):
        fx.save(os.path.join(self.sliced, "pieces", "button-center.png"), 5, 5, fx.solid(5, 5, (1, 1, 1, 255)))
        (code, _o, err), _out = self.cmp()
        self.assertEqual(code, 1)
        self.assertIn("expected 16x16", err)


class Stretch(unittest.TestCase):
    def test_axis_map(self):
        self.assertEqual(slice_ui.axis_map(3, 1, 1, 5), [0, 1, 1, 1, 2])
        self.assertEqual(slice_ui.axis_map(3, 1, 1, 3), [0, 1, 2])
        self.assertEqual(slice_ui.axis_map(5, 2, 2, 9), [0, 1, 2, 2, 2, 2, 2, 3, 4])

    def test_exact_stretch_of_a_3x3(self):
        names = [(i * 20, 0, 0, 255) for i in range(9)]
        src = b"".join(bytes(p) for p in names)
        out = slice_ui.stretch_nine_slice(src, 3, 3, slice_ui.Insets(1, 1, 1, 1), 5, 4)
        px = [out[i:i + 4] for i in range(0, len(out), 4)]
        rows = [[px[y * 5 + x][0] // 20 for x in range(5)] for y in range(4)]
        self.assertEqual(rows, [[0, 1, 1, 1, 2], [3, 4, 4, 4, 5], [3, 4, 4, 4, 5], [6, 7, 7, 7, 8]])

    def test_target_smaller_than_borders(self):
        with self.assertRaises(slice_ui.UsageError):
            slice_ui.stretch_nine_slice(bytes(4 * 9), 3, 3, slice_ui.Insets(1, 1, 1, 1), 1, 5)

    def test_non_uniform_centre_fails_threshold_only_with_strict(self):
        with tempfile.TemporaryDirectory() as tmp:
            stripes = bytearray()
            for y in range(12):
                for x in range(12):
                    stripes += bytes((0, 0, 0, 255)) if (x // 2) % 2 else bytes((255, 255, 255, 255))
            src = fx.save(os.path.join(tmp, "s.png"), 12, 12, bytes(stripes))
            sliced = os.path.join(tmp, "sl")
            fx.run_cli(slice_ui.main, [src, "--out", sliced, "--left", "2", "--right", "2", "--top", "2",
                                       "--bottom", "2"])
            code, _o, err = fx.run_cli(compare.main, [sliced, "--out", os.path.join(tmp, "c1")])
            self.assertEqual(code, 0)
            self.assertIn("not uniform", err)
            code, _o, _e = fx.run_cli(compare.main, [sliced, "--out", os.path.join(tmp, "c2"), "--strict"])
            self.assertEqual(code, 2)


class Reference(Base):
    def _stretched(self):
        _res, out = self.cmp("--sizes", "48x24", out=os.path.join(self.tmp, "first"))
        return os.path.join(out, "stretch_48x24.png")

    def test_identical_reference_gives_zero(self):
        ref = self._stretched()
        (code, _o, err), out = self.cmp("--sizes", "48x24", "--reference", ref, "--strict")
        self.assertEqual(code, 0, err)
        r = self.report(out)["sizes"][0]["reference"]
        self.assertEqual((r["mean_abs_diff"], r["percent_diff_pixels"], r["max_abs_diff"]), (0, 0, 0))

    def test_one_changed_pixel_gives_exact_numbers(self):
        img = png_io.read_png(self._stretched())
        px = bytearray(img.rgba)
        i = (12 * 48 + 24) * 4
        self.assertEqual(px[i + 3], 255)
        px[i] = px[i] + 100 if px[i] < 156 else px[i] - 100
        ref = fx.save(os.path.join(self.tmp, "ref.png"), 48, 24, bytes(px))
        (code, _o, _e), out = self.cmp("--sizes", "48x24", "--reference", ref)
        self.assertEqual(code, 0)
        r = self.report(out)["sizes"][0]["reference"]
        self.assertAlmostEqual(r["mean_abs_diff"], 100 / (48 * 24 * 4), places=4)
        self.assertAlmostEqual(r["percent_diff_pixels"], 100 / (48 * 24), places=4)
        self.assertEqual(r["differing_pixels"], 1)
        # thresholds: exit 2 only with --strict
        args = ["--sizes", "48x24", "--reference", ref, "--max-mean-diff", "0.01", "--max-diff-percent", "0.05"]
        (code, _o, err), _out = self.cmp(*args, "--strict", out=os.path.join(self.tmp, "s"))
        self.assertEqual(code, 2)
        self.assertIn("reference mean abs diff", err)
        (code, _o, _e), _out = self.cmp(*args, out=os.path.join(self.tmp, "ns"))
        self.assertEqual(code, 0)
        # diff image: same size as the stretched image, red at the changed pixel
        diff = png_io.read_png(os.path.join(out, "diff_48x24.png"))
        self.assertEqual((diff.width, diff.height), (48, 24))
        self.assertEqual(diff.rgba[i:i + 4], b"\xff\x00\x00\xff")

    def test_reference_of_other_size_is_resampled(self):
        (code, _o, err), out = self.cmp("--sizes", "48x48", "--reference", self.button, "--resample", "bilinear")
        self.assertEqual(code, 0, err)
        ref = self.report(out)["sizes"][0]["reference"]
        self.assertEqual(ref["resample"], "bilinear")
        self.assertGreaterEqual(ref["mean_abs_diff"], 0)
        self.assertTrue(os.path.exists(os.path.join(out, "diff_48x48.png")))


class Metrics(unittest.TestCase):
    def test_diff_stats_exact_on_2x2(self):
        a = bytes([10, 10, 10, 255] * 4)
        b = bytearray(a)
        b[4] = 10 + 40
        s = compare.diff_stats(a, bytes(b), 8)
        self.assertEqual(s["differing_pixels"], 1)
        self.assertAlmostEqual(s["percent_diff_pixels"], 25.0)
        self.assertAlmostEqual(s["mean_abs_diff"], 40 / 16)
        self.assertEqual(s["max_abs_diff"], 40)

    def test_identical_images_zero_and_threshold_boundary(self):
        a = fx.pattern_bytes(16)
        self.assertEqual(compare.diff_stats(a, a, 0)["differing_pixels"], 0)
        b = bytearray(a)
        b[0] = (b[0] + 8) % 256 if b[0] < 248 else b[0] - 8
        self.assertEqual(compare.diff_stats(a, bytes(b), 8)["differing_pixels"], 0)
        self.assertEqual(compare.diff_stats(a, bytes(b), 7)["differing_pixels"], 1)

    def test_one_by_one_images(self):
        s = compare.diff_stats(bytes((1, 2, 3, 255)), bytes((1, 2, 3, 0)), 8)
        self.assertEqual(s["differing_pixels"], 1)  # alpha difference counts
        self.assertAlmostEqual(s["mean_abs_diff"], 255 / 4)

    def test_resize_nearest_and_bilinear(self):
        px = bytes((10, 20, 30, 255, 200, 100, 50, 255))
        self.assertEqual(compare.resize_nearest(px, 2, 1, 4, 1), px[:4] * 2 + px[4:] * 2)
        self.assertEqual(compare.resize_bilinear(px, 2, 1, 2, 1), px)
        one = bytes((9, 8, 7, 6))
        self.assertEqual(compare.resize_bilinear(one, 1, 1, 3, 2), one * 6)

    def _halo_image(self, white_rgb):
        T = bytes(4)
        W = bytes(white_rgb) + bytes((128,))
        D = bytes((0, 0, 0, 255))
        return b"".join([T * 5, T + W + D + D + T, T * 5]), 5, 3

    def test_alpha_halo_detected(self):
        rgba, w, h = self._halo_image((255, 255, 255))
        s = compare.halo_stats(rgba, w, h, 96)
        self.assertEqual((s["halo_pixels"], s["semi_transparent_edge_pixels"]), (1, 1))
        self.assertGreater(s["halo_percent"], 0)

    def test_clean_edge_has_no_halo(self):
        rgba, w, h = self._halo_image((0, 0, 0))
        self.assertEqual(compare.halo_stats(rgba, w, h, 96)["halo_pixels"], 0)

    def test_halo_failure_reported_by_cli(self):
        with tempfile.TemporaryDirectory() as tmp:
            rgba, w, h = self._halo_image((255, 255, 255))
            src = fx.save(os.path.join(tmp, "h.png"), w, h, rgba)
            sliced = os.path.join(tmp, "s")
            fx.run_cli(slice_ui.main, [src, "--out", sliced, "--left", "1", "--right", "1"])
            code, _o, err = fx.run_cli(compare.main, [sliced, "--out", os.path.join(tmp, "c"), "--sizes", "10x3",
                                                      "--strict", "--max-halo-percent", "1"])
            self.assertEqual(code, 2)
            self.assertIn("alpha halo", err)


class Usage(Base):
    def test_missing_input(self):
        code, _o, err = fx.run_cli(compare.main, [os.path.join(self.tmp, "nothing"), "--out", self.tmp + "/x"])
        self.assertEqual(code, 1)
        self.assertIn("not found", err)

    def test_size_smaller_than_borders(self):
        (code, _o, err), _out = self.cmp("--sizes", "7x30")
        self.assertEqual(code, 1)
        self.assertIn("smaller than the fixed borders", err)

    def test_bad_thresholds_and_sizes(self):
        self.assertEqual(self.cmp("--pixel-threshold", "300")[0][0], 1)
        self.assertEqual(self.cmp("--sizes", "abc")[0][0], 1)
        self.assertEqual(self.cmp("--scales", "0x2")[0][0], 1)

    def test_existing_output_needs_force_and_is_backed_up(self):
        out = os.path.join(self.tmp, "same")
        self.assertEqual(self.cmp(out=out)[0][0], 0)
        (code, _o, err), _ = self.cmp(out=out)
        self.assertEqual(code, 1)
        self.assertIn("refusing to overwrite", err)
        (code, _o, _e), _ = self.cmp("--force", out=out)
        self.assertEqual(code, 0)
        self.assertTrue(any(d.startswith("compare_backup_") for d in os.listdir(out)))

    def test_accepts_json_path_and_deterministic_report(self):
        a, b = os.path.join(self.tmp, "a"), os.path.join(self.tmp, "b")
        fx.run_cli(compare.main, [os.path.join(self.sliced, "slice_values.json"), "--out", a])
        fx.run_cli(compare.main, [self.sliced, "--out", b])
        for name in ("compare.json", "stretch_48x24.png"):
            with open(os.path.join(a, name), "rb") as x, open(os.path.join(b, name), "rb") as y:
                self.assertEqual(x.read(), y.read())


if __name__ == "__main__":
    unittest.main()
