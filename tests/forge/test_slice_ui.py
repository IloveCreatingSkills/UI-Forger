import hashlib
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import png_io  # noqa: E402
import slice_ui  # noqa: E402

INS4 = ["--left", "4", "--right", "4", "--top", "4", "--bottom", "4"]


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = self._tmp.name
        self.addCleanup(self._tmp.cleanup)
        self.button = fx.save(os.path.join(self.tmp, "button.png"), 24, 24, fx.button())

    def cut(self, src, out, *extra):
        return fx.run_cli(slice_ui.main, [src, "--out", out, *extra])

    def values(self, out, name="slice_values.json"):
        with open(os.path.join(out, name), "rb") as handle:
            return json.loads(handle.read().decode("utf-8"))


class Cutting(Base):
    def test_nine_pieces_with_expected_sizes(self):
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(self.button, out, *INS4)
        self.assertEqual(code, 0, err)
        files = os.listdir(os.path.join(out, "pieces"))
        self.assertEqual(len(files), 9)
        sizes = {f: (lambda i: (i.width, i.height))(png_io.read_png(os.path.join(out, "pieces", f))) for f in files}
        self.assertEqual(sizes["button-top-left.png"], (4, 4))
        self.assertEqual(sizes["button-top.png"], (16, 4))
        self.assertEqual(sizes["button-left.png"], (4, 16))
        self.assertEqual(sizes["button-center.png"], (16, 16))
        self.assertEqual(sizes["button-bottom-right.png"], (4, 4))

    def test_json_values_and_luau(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4)
        v = self.values(out)
        self.assertEqual(v["schema_version"], 1)
        self.assertEqual(v["insets"], {"left": 4, "right": 4, "top": 4, "bottom": 4})
        self.assertEqual(v["source"]["width"], 24)
        self.assertEqual(v["roblox"]["ScaleType"], "Slice")
        self.assertEqual(v["roblox"]["SliceCenter"], {"min": {"x": 4, "y": 4}, "max": {"x": 20, "y": 20}})
        self.assertEqual(v["roblox"]["SliceScale"], 1)
        self.assertIn("Rect.new(4, 4, 20, 20)", v["roblox"]["luau"])
        self.assertIn("Enum.ScaleType.Slice", v["roblox"]["luau"])
        self.assertIsNone(v["atlas"])
        self.assertEqual(v["tool_version"], slice_ui.TOOL_VERSION)
        self.assertEqual(v["pixel_ratio"], 1)
        self.assertEqual(len(v["pieces"]), 9)
        self.assertEqual(v["warnings"], [])

    def test_round_trip_pieces_rebuild_the_source(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4)
        v = self.values(out)
        placed = []
        for p in v["pieces"]:
            img = png_io.read_png(os.path.join(out, p["file"]))
            placed.append((p["x"], p["y"], p["w"], p["h"], img.rgba))
        rebuilt = slice_ui.assemble_pieces(24, 24, placed)
        self.assertEqual(rebuilt, png_io.read_png(self.button).rgba)

    def test_source_copy_is_byte_identical(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4)
        with open(self.button, "rb") as a, open(os.path.join(out, "button.png"), "rb") as b:
            self.assertEqual(a.read(), b.read())

    def test_zero_border_pieces_are_omitted(self):
        out = os.path.join(self.tmp, "o")
        code, _o, _e = self.cut(self.button, out, "--left", "0", "--right", "4", "--top", "4", "--bottom", "4")
        self.assertEqual(code, 0)
        v = self.values(out)
        self.assertEqual(len(v["pieces"]), 6)
        self.assertEqual({o["name"] for o in v["omitted"]}, {"top-left", "left", "bottom-left"})
        self.assertEqual(len(os.listdir(os.path.join(out, "pieces"))), 6)

    def test_odd_size_image(self):
        src = fx.save(os.path.join(self.tmp, "odd.png"), 7, 5, fx.pattern_bytes(7 * 5 * 4))
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(src, out, "--left", "2", "--right", "3", "--top", "1", "--bottom", "2")
        self.assertEqual(code, 0, err)
        v = self.values(out)
        self.assertEqual(v["roblox"]["SliceCenter"]["max"], {"x": 4, "y": 3})
        center = [p for p in v["pieces"] if p["name"] == "center"][0]
        self.assertEqual((center["w"], center["h"]), (2, 2))
        placed = [(p["x"], p["y"], p["w"], p["h"], png_io.read_png(os.path.join(out, p["file"])).rgba)
                  for p in v["pieces"]]
        self.assertEqual(slice_ui.assemble_pieces(7, 5, placed), png_io.read_png(src).rgba)

    def test_one_pixel_centre_warns(self):
        src = fx.save(os.path.join(self.tmp, "odd.png"), 7, 5, fx.solid(7, 5, (9, 9, 9, 255)))
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(src, out, "--left", "3", "--right", "3", "--top", "2", "--bottom", "2")
        self.assertEqual(code, 0)
        self.assertIn("centre is 1 px wide", err)
        self.assertIn("centre is 1 px tall", err)
        self.assertEqual(len(self.values(out)["warnings"]), 2)

    def test_strict_exit_code_two_with_warnings_and_zero_without(self):
        src = fx.save(os.path.join(self.tmp, "one.png"), 7, 5, fx.solid(7, 5, (9, 9, 9, 255)))
        args = ["--left", "3", "--right", "3", "--top", "2", "--bottom", "2", "--strict"]
        self.assertEqual(self.cut(src, os.path.join(self.tmp, "a"), *args)[0], 2)
        code, _o, err = self.cut(self.button, os.path.join(self.tmp, "b"), *INS4, "--strict")
        self.assertEqual((code, err), (0, ""))

    def test_one_by_one_image(self):
        src = fx.save(os.path.join(self.tmp, "p.png"), 1, 1, bytes((1, 2, 3, 255)))
        code, _o, err = self.cut(src, os.path.join(self.tmp, "o"), "--left", "0")
        self.assertEqual(code, 0, err)
        self.assertEqual(len(self.values(os.path.join(self.tmp, "o"))["pieces"]), 1)

    def test_transparent_pixels_preserved(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4)
        corner = png_io.read_png(os.path.join(out, "pieces", "button-top-left.png"))
        self.assertEqual(corner.rgba[0:4], b"\x00\x00\x00\x00")
        expected = png_io.read_png(self.button).rgba[3::4].count(0)
        self.assertGreater(expected, 0)
        self.assertEqual(self.values(out)["source"]["transparent_pixels"], expected)

    def test_fully_transparent_image_warns(self):
        src = fx.save(os.path.join(self.tmp, "t.png"), 8, 8, bytes(8 * 8 * 4))
        code, _o, err = self.cut(src, os.path.join(self.tmp, "o"), "--left", "3", "--right", "3", "--top", "3",
                                 "--bottom", "3")
        self.assertEqual(code, 0, err)
        self.assertIn("fully transparent", err)

    def test_stretch_zone_variation_warns(self):
        stripes = bytearray()
        for y in range(12):
            for x in range(12):
                stripes += bytes((0, 0, 0, 255)) if (x // 2) % 2 else bytes((255, 255, 255, 255))
        src = fx.save(os.path.join(self.tmp, "s.png"), 12, 12, bytes(stripes))
        code, _o, err = self.cut(src, os.path.join(self.tmp, "o"), "--left", "2", "--right", "2",
                                 "--top", "2", "--bottom", "2")
        self.assertEqual(code, 0)
        self.assertIn("varies along x", err)

    def test_pixel_ratio_sets_slice_scale(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4, "--pixel-ratio", "2")
        self.assertEqual(self.values(out)["roblox"]["SliceScale"], 0.5)
        out2 = os.path.join(self.tmp, "o2")
        self.cut(self.button, out2, *INS4, "--pixel-ratio", "2", "--slice-scale", "0.25")
        v = self.values(out2)
        self.assertEqual(v["roblox"]["SliceScale"], 0.25)
        self.assertIn("image.SliceScale = 0.25", v["roblox"]["luau"])


class Validation(Base):
    def test_left_plus_right_equal_width_rejected(self):
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(self.button, out, "--left", "12", "--right", "12", "--top", "4", "--bottom", "4")
        self.assertEqual(code, 1)
        self.assertIn("centre needs at least 1 px", err)
        self.assertFalse(os.path.exists(out))

    def test_border_larger_than_image_rejected(self):
        code, _o, err = self.cut(self.button, os.path.join(self.tmp, "o"), "--left", "30")
        self.assertEqual(code, 1)
        self.assertIn("error", err)

    def test_border_over_half_warns_but_works(self):
        code, _o, err = self.cut(self.button, os.path.join(self.tmp, "o"), "--left", "15", "--right", "2")
        self.assertEqual(code, 0)
        self.assertIn("more than half", err)

    def test_negative_border_rejected(self):
        code, _o, err = self.cut(self.button, os.path.join(self.tmp, "o"), "--left", "-1")
        self.assertEqual(code, 1)
        self.assertIn("0 or larger", err)

    def test_non_integer_border_rejected(self):
        code, _o, _e = self.cut(self.button, os.path.join(self.tmp, "o"), "--left", "1.5")
        self.assertEqual(code, 1)

    def test_non_png_input_rejected_with_hint(self):
        jpg = os.path.join(self.tmp, "x.png")
        with open(jpg, "wb") as handle:
            handle.write(b"\xff\xd8\xff\xe0" + bytes(50))
        code, _o, err = self.cut(jpg, os.path.join(self.tmp, "o"), "--left", "1")
        self.assertEqual(code, 1)
        self.assertIn("convert JPEG/WebP to PNG first", err)

    def test_missing_input(self):
        code, _o, err = self.cut(os.path.join(self.tmp, "nope.png"), os.path.join(self.tmp, "o"), "--left", "1")
        self.assertEqual(code, 1)
        self.assertIn("cannot read input", err)

    def test_auto_and_manual_conflict_and_nothing_given(self):
        self.assertEqual(self.cut(self.button, os.path.join(self.tmp, "o"), "--auto", "--left", "4")[0], 1)
        self.assertEqual(self.cut(self.button, os.path.join(self.tmp, "o"))[0], 1)

    def test_out_required_without_dry_run(self):
        code, _o, err = fx.run_cli(slice_ui.main, [self.button, "--left", "4"])
        self.assertEqual(code, 1)
        self.assertIn("--out", err)

    def test_help_exits_zero(self):
        code, out, _e = fx.run_cli(slice_ui.main, ["--help"])
        self.assertEqual(code, 0)
        self.assertIn("--auto", out)
        self.assertIn("SliceCenter", out)


class OutputSafety(Base):
    def test_existing_output_refused_without_force(self):
        out = os.path.join(self.tmp, "o")
        self.assertEqual(self.cut(self.button, out, *INS4)[0], 0)
        before = self.values(out)
        code, _o, err = self.cut(self.button, out, *INS4)
        self.assertEqual(code, 1)
        self.assertIn("refusing to overwrite", err)
        self.assertEqual(self.values(out), before)

    def test_force_makes_backup_then_overwrites(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4)
        old = self.values(out)
        code, o, _e = self.cut(self.button, out, "--left", "3", "--right", "3", "--top", "3", "--bottom", "3",
                               "--force")
        self.assertEqual(code, 0)
        self.assertIn("backed up", o)
        backups = [d for d in os.listdir(out) if d.startswith("slice_backup_")]
        self.assertEqual(len(backups), 1)
        with open(os.path.join(out, backups[0], "slice_values.json"), "rb") as handle:
            self.assertEqual(json.loads(handle.read().decode("utf-8")), old)
        self.assertTrue(os.path.exists(os.path.join(out, backups[0], "pieces", "button-center.png")))
        self.assertEqual(self.values(out)["insets"]["left"], 3)

    def test_dry_run_prints_json_and_writes_nothing(self):
        out = os.path.join(self.tmp, "o")
        code, stdout, _e = fx.run_cli(slice_ui.main, [self.button, "--out", out, *INS4, "--dry-run"])
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(stdout)["insets"]["top"], 4)
        self.assertFalse(os.path.exists(out))

    def test_dry_run_needs_no_out(self):
        code, stdout, _e = fx.run_cli(slice_ui.main, [self.button, *INS4, "--dry-run"])
        self.assertEqual(code, 0)
        self.assertIn('"SliceCenter"', stdout)

    @staticmethod
    def _sha(path):
        with open(path, "rb") as handle:
            return hashlib.sha256(handle.read()).hexdigest()

    def test_deterministic_outputs(self):
        hashes = []
        for name in ("a", "b"):
            out = os.path.join(self.tmp, name)
            self.cut(self.button, out, *INS4)
            hashes.append({rel: self._sha(os.path.join(out, rel)) for rel in fx.list_files(out)})
        self.assertEqual(hashes[0], hashes[1])
        self.assertEqual(len(hashes[0]), 11)

    def test_state_suffix_names(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4, "--state", "Hover")
        files = fx.list_files(out)
        self.assertIn("button--hover.png", files)
        self.assertIn("pieces/button-top-left--hover.png", files)
        self.assertIn("slice_values--hover.json", files)
        self.assertEqual(self.values(out, "slice_values--hover.json")["state"], "hover")

    def test_name_option_and_rename_on_collision(self):
        out = os.path.join(self.tmp, "o")
        self.cut(self.button, out, *INS4, "--name", "My Fancy Button!")
        self.assertIn("my-fancy-button.png", fx.list_files(out))
        code, _o, err = self.cut(self.button, out, *INS4, "--name", "My Fancy Button!", "--rename-on-collision")
        self.assertEqual(code, 0, err)
        files = fx.list_files(out)
        self.assertIn("my-fancy-button-2.png", files)
        self.assertIn("pieces/my-fancy-button-2-center.png", files)
        self.assertIn("slice_values-2.json", files)
        self.assertEqual(self.values(out, "slice_values-2.json")["asset_name"], "my-fancy-button-2")

    def test_input_inside_out_folder_is_not_copied_over_itself(self):
        out = os.path.join(self.tmp, "o")
        os.makedirs(out)
        src = fx.save(os.path.join(out, "button.png"), 24, 24, fx.button())
        code, _o, err = self.cut(src, out, *INS4)
        self.assertEqual(code, 0, err)


class Naming(unittest.TestCase):
    def test_slugify(self):
        self.assertEqual(slice_ui.slugify("My  Cool_Button!"), "my-cool-button")
        self.assertEqual(slice_ui.slugify("Çağrı Düğme"), "cagri-dugme")
        self.assertEqual(slice_ui.slugify("***"), "asset")

    def test_slugify_max_48(self):
        slug = slice_ui.slugify("a" * 20 + " " + "b" * 60)
        self.assertLessEqual(len(slug), 48)
        self.assertFalse(slug.endswith("-"))

    def test_unique_slug_suffixes(self):
        self.assertEqual(slice_ui.unique_slug("x", []), "x")
        self.assertEqual(slice_ui.unique_slug("x", ["x"]), "x-2")
        self.assertEqual(slice_ui.unique_slug("x", ["x", "x-2"]), "x-3")
        long = "a" * 48
        self.assertLessEqual(len(slice_ui.unique_slug(long, [long])), 48)


class AutoDetect(Base):
    def test_detects_button_borders(self):
        out = os.path.join(self.tmp, "o")
        code, o, err = self.cut(self.button, out, "--auto")
        self.assertEqual(code, 0, err)
        v = self.values(out)
        self.assertEqual(v["insets"], {"left": 4, "right": 4, "top": 4, "bottom": 4})
        auto = v["auto_detect"]
        self.assertEqual(auto["confidence_label"], "high")
        self.assertLessEqual(auto["confidence"], 0.95)
        self.assertIn("heuristic", o)
        self.assertEqual(v["warnings"], [])

    def test_transparent_margin_is_ignored_and_reported(self):
        px, w, h = fx.padded(fx.button(), 24, 24, 6)
        src = fx.save(os.path.join(self.tmp, "pad.png"), w, h, px)
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(src, out, "--auto")
        self.assertEqual(code, 0, err)
        self.assertEqual(self.values(out)["insets"], {"left": 10, "right": 10, "top": 10, "bottom": 10})
        self.assertIn("transparent", err)

    def test_noise_gives_low_confidence_and_warnings(self):
        src = fx.save(os.path.join(self.tmp, "n.png"), 16, 16, fx.pattern_bytes(16 * 16 * 4, seed=3))
        out = os.path.join(self.tmp, "o")
        code, _o, err = self.cut(src, out, "--auto")
        self.assertEqual(code, 0)
        auto = self.values(out)["auto_detect"]
        self.assertEqual(auto["confidence_label"], "low")
        self.assertLess(auto["confidence"], 0.4)
        self.assertIn("confidence is low", err)

    def test_auto_never_claims_certainty(self):
        img = png_io.read_png(self.button)
        _ins, details, _w = slice_ui.detect_insets(img)
        self.assertLess(details["confidence"], 1.0)
        self.assertIn("not a guarantee", details["note"])

    def test_auto_on_uniform_image_warns(self):
        src = fx.save(os.path.join(self.tmp, "u.png"), 10, 10, fx.solid(10, 10, (5, 5, 5, 255)))
        code, _o, err = self.cut(src, os.path.join(self.tmp, "o"), "--auto")
        self.assertEqual(code, 0)
        self.assertIn("no horizontal border", err)


if __name__ == "__main__":
    unittest.main()
