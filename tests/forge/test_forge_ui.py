"""Tests for forge_raster.py, forge_ui.py, verify_kit.py, contact_sheet.py and the compare.py --halo-mode option."""
import ast
import contextlib
import hashlib
import json
import math
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import compare  # noqa: E402
import contact_sheet  # noqa: E402
import forge_raster as fr  # noqa: E402
import forge_theme as ft  # noqa: E402
import forge_ui  # noqa: E402
import png_io  # noqa: E402
import slice_ui  # noqa: E402
import verify_kit  # noqa: E402

SHIPPED = ("flat-modern", "neon", "cartoon-outline", "glass")
THEMES = {name: ft.load_theme(name) for name in SHIPPED}
KIT_N = sum(len(c.states) for c in forge_ui.COMPONENTS.values())   # assets of one `--kit` (v0.3: 58; v0.2: 24)


def forge(theme="neon", component="button", state="normal", **kw):
    return forge_ui.forge_asset(THEMES[theme] if isinstance(theme, str) else theme, component, state, **kw)


def px(asset, x, y):
    i = (y * asset.width + x) * 4
    return tuple(asset.rgba[i:i + 4])


def run_forge(*args):
    return fx.run_cli(forge_ui.main, list(args))


# ------------------------------------------------------------------------------------------ rasteriser

class Rasteriser(unittest.TestCase):
    def test_aligned_rectangle_is_exact(self):
        m = fr.rounded_rect_mask(8, 6, (2, 1, 6, 5), (0, 0, 0, 0), 4)
        for y in range(6):
            for x in range(8):
                self.assertEqual(m.at(x, y), 255 if (2 <= x < 6 and 1 <= y < 5) else 0)

    def test_fractional_edge_coverage(self):
        m = fr.rounded_rect_mask(6, 4, (1.5, 0, 5.0, 4), (0, 0, 0, 0), 4)
        self.assertEqual(m.at(0, 1), 0)
        self.assertEqual(m.at(1, 1), 128)  # half of pixel 1 covered = 8 of 16 samples
        self.assertEqual(m.at(2, 1), 255)

    def test_antialiasing_is_mirror_symmetric(self):
        for radii in ((10, 10, 10, 10), (3.3, 3.3, 3.3, 3.3), (16, 16, 16, 16)):
            for ss in (1, 3, 4, 8):
                with self.subTest(radii=radii[0], ss=ss):
                    m = fr.rounded_rect_mask(40, 32, (1.5, 2.5, 38.5, 29.5), radii, ss)
                    self.assertTrue(all(r == r[::-1] for r in m.rows), "left-right")
                    self.assertEqual(m.rows, m.rows[::-1], "top-bottom")

    def test_rounded_corner_area_matches_geometry(self):
        r, w, h = 12.0, 60, 40
        m = fr.rounded_rect_mask(w + 4, h + 4, (2, 2, 2 + w, 2 + h), (r,) * 4, 8)
        expected = w * h - (4 - math.pi) * r * r
        self.assertAlmostEqual(m.total(), expected, delta=expected * 0.004)

    def test_zero_radius_equals_plain_rect(self):
        a = fr.rounded_rect_mask(20, 20, (3, 3, 17, 17), (0, 0, 0, 0), 4)
        self.assertEqual(a.total(), 14 * 14)

    def test_radius_larger_than_half_is_clamped(self):
        radii, clamped = fr.clamp_radii(20, 10, (8, 8, 8, 8))
        self.assertTrue(clamped)
        self.assertEqual(radii, (5.0, 5.0, 5.0, 5.0))
        radii, clamped = fr.clamp_radii(20, 10, (4, 4, 4, 4))
        self.assertFalse(clamped)

    def test_radius_clamp_gives_a_warning_in_the_generator(self):
        data = {"name": "round", "radius": 60, "colours": {"surface": "#444444", "border": "#888888", "accent": "#00aaff"}}
        theme = ft.parse_theme(data, "round.json")
        geo = forge_ui.compute_geometry(theme, forge_ui.COMPONENTS["button"])
        self.assertTrue(any("clamped" in w for w in geo.warnings))
        a = forge_ui.forge_asset(theme, "button")
        self.assertTrue(any("clamped" in w for w in a.warnings))

    def test_per_corner_radii(self):
        m = fr.rounded_rect_mask(30, 30, (0, 0, 30, 30), (14, 0, 0, 0), 4)
        self.assertLess(m.at(0, 0), 20)      # rounded corner is mostly empty
        self.assertEqual(m.at(29, 0), 255)   # the others are square
        self.assertEqual(m.at(29, 29), 255)
        self.assertEqual(m.at(0, 29), 255)

    def test_ss_one_gives_hard_edges_and_ss_levels_agree_on_area(self):
        hard = fr.rounded_rect_mask(32, 32, (2, 2, 30, 30), (9,) * 4, 1)
        self.assertEqual({v for r in hard.rows for v in r}, {0, 255})
        areas = [fr.rounded_rect_mask(32, 32, (2, 2, 30, 30), (9,) * 4, ss).total() for ss in (2, 4, 8)]
        self.assertAlmostEqual(areas[0], areas[2], delta=2.5)
        self.assertAlmostEqual(areas[1], areas[2], delta=1.0)

    def test_ring_and_inside_partition_the_shape(self):
        rect, radii = (2.0, 2.0, 38.0, 30.0), (8.0,) * 4
        outer = fr.rounded_rect_mask(40, 32, rect, radii, 4)
        inner = fr.rounded_rect_mask(40, 32, *fr.inset_shape(rect, radii, 3), 4)
        ring = fr.mask_subtract(outer, inner)
        for y in range(32):
            for x in range(40):
                self.assertEqual(ring.at(x, y) + inner.at(x, y), outer.at(x, y))

    def test_grown_shape_for_an_outer_border(self):
        rect, radii = (6.0, 6.0, 26.0, 26.0), (4.0,) * 4
        base = fr.rounded_rect_mask(32, 32, rect, radii, 4)
        grown = fr.rounded_rect_mask(32, 32, *fr.inset_shape(rect, radii, -2), 4)
        self.assertGreater(grown.total(), base.total())
        self.assertEqual(grown.at(4, 16), 255)
        self.assertEqual(base.at(4, 16), 0)

    def test_blur_stays_within_its_radius_and_keeps_mass(self):
        src = fr.rounded_rect_mask(48, 48, (18, 18, 30, 30), (3,) * 4, 4)
        blurred = fr.mask_blur(src, 6)
        self.assertEqual(blurred.at(18 - 7, 24), 0)
        self.assertEqual(blurred.at(30 + 6, 24), 0)
        self.assertAlmostEqual(blurred.total(), src.total(), delta=src.total() * 0.01)
        self.assertEqual(fr.mask_blur(src, 6).rows, blurred.rows)  # deterministic
        self.assertTrue(all(r == r[::-1] for r in blurred.rows))

    def test_blur_radius_split(self):
        self.assertEqual(fr.split_blur_radius(8), [3, 3, 2])
        self.assertEqual(sum(fr.split_blur_radius(7)), 7)
        self.assertEqual(fr.split_blur_radius(0), [0, 0, 0])

    def test_vertical_gradient_endpoints_and_monotonic(self):
        canvas = fr.Canvas(4, 20)
        full = fr.Mask(4, 20, [b"\xff" * 4] * 20)
        canvas.draw(full, fr.LinearGradient("vertical", 0, 20, (0, 0, 0, 1), (200, 100, 50, 1)))
        data = canvas.to_rgba()
        reds = [data[(y * 4) * 4] for y in range(20)]
        self.assertEqual(reds, sorted(reds))
        self.assertLess(reds[0], 8)
        self.assertGreater(reds[-1], 190)
        self.assertEqual(data[3], 255)

    def test_horizontal_gradient_varies_along_x(self):
        canvas = fr.Canvas(16, 2)
        canvas.draw(fr.Mask(16, 2, [b"\xff" * 16] * 2), fr.LinearGradient("horizontal", 0, 16, (255, 0, 0, 1), (0, 0, 255, 1)))
        data = canvas.to_rgba()
        self.assertGreater(data[0], data[15 * 4])
        self.assertLess(data[2], data[15 * 4 + 2])

    def test_alpha_compositing_is_premultiplied_and_output_is_straight(self):
        canvas = fr.Canvas(1, 1)
        full = fr.Mask(1, 1, [b"\xff"])
        canvas.draw(full, fr.Solid((0, 0, 255, 1.0)), 0.5)       # 50 % blue
        canvas.draw(full, fr.Solid((255, 0, 0, 1.0)), 0.5)       # 50 % red over it
        r, g, b, a = canvas.to_rgba()
        self.assertEqual(a, 191)                                  # 1 - 0.5 * 0.5 = 0.75
        self.assertAlmostEqual(r, 170, delta=1)                   # (255 * .5) / .75
        self.assertAlmostEqual(b, 85, delta=1)
        self.assertEqual(g, 0)

    def test_partition_regions_leave_no_seam(self):
        ring = fr.rounded_rect_mask(24, 24, (1, 1, 23, 23), (6,) * 4, 4)
        inner = fr.rounded_rect_mask(24, 24, *fr.inset_shape((1.0, 1.0, 23.0, 23.0), (6.0,) * 4, 2), 4)
        sil = ring
        ring = fr.mask_subtract(sil, inner)
        canvas = fr.Canvas(24, 24)
        canvas.draw_regions([(ring, fr.Solid((255, 255, 255, 1)), 1.0), (inner, fr.Solid((0, 0, 0, 1)), 1.0)])
        data = canvas.to_rgba()
        for y in range(24):
            for x in range(24):
                self.assertEqual(data[(y * 24 + x) * 4 + 3], sil.at(x, y), (x, y))

    def test_fully_transparent_pixels_have_zero_rgb(self):
        a = forge("neon", "button")
        for i in range(0, len(a.rgba), 4):
            if a.rgba[i + 3] == 0:
                self.assertEqual(a.rgba[i:i + 3], b"\x00\x00\x00")

    def test_inner_shadow_and_crescent_masks_hug_the_top(self):
        shape = fr.rounded_rect_mask(30, 30, (2, 2, 28, 28), (5,) * 4, 4)
        cres = fr.mask_crescent(shape, 2)
        self.assertGreater(cres.at(15, 2), 200)
        self.assertEqual(cres.at(15, 10), 0)
        inner = fr.mask_inner_shadow(shape, 0, 2, 3)
        self.assertGreater(inner.at(15, 3), inner.at(15, 12))
        self.assertEqual(inner.at(15, 20), 0)

    def test_mask_offset(self):
        m = fr.Mask(4, 3, [b"\xff\x00\x00\x00", bytes(4), bytes(4)])
        moved = fr.mask_offset(m, 2, 1)
        self.assertEqual(moved.rows[1], b"\x00\x00\xff\x00")
        self.assertEqual(moved.rows[0], bytes(4))


# ------------------------------------------------------------------------------------------ components

class Components(unittest.TestCase):
    def test_default_sizes_and_scale(self):
        for name, comp in forge_ui.COMPONENTS.items():
            for scale in (1, 2):
                with self.subTest(component=name, scale=scale):
                    a = forge("flat-modern", name, "normal", scale=scale)
                    self.assertEqual((a.width, a.height), (comp.size[0] * scale, comp.size[1] * scale))
                    self.assertEqual(len(a.rgba), a.width * a.height * 4)
                    self.assertEqual(a.pixel_ratio, scale)

    def test_size_override(self):
        a = forge("glass", "button", size=(150, 60))
        self.assertEqual((a.width, a.height), (150, 60))

    def test_scale_two_insets_are_double_on_stretch_axes(self):
        a1, a2 = forge("neon", "panel"), forge("neon", "panel", scale=2)
        self.assertEqual(tuple(2 * v for v in (a1.insets.left, a1.insets.top)), (a2.insets.left, a2.insets.top))

    def test_shadow_and_glow_stay_inside_the_image(self):
        # A side that has a transparent margin must end with (almost) nothing in its outermost pixel line: the
        # blurred tail only just reaches it (a tiny kernel leaves up to ~1/9 of the shadow alpha there).
        for theme in ("flat-modern", "neon", "cartoon-outline", "glass"):
            for comp in ("button", "panel", "toggle-knob"):
                a = forge(theme, comp)
                margins = forge_ui.compute_geometry(THEMES[theme], forge_ui.COMPONENTS[comp]).margins
                w, h = a.width, a.height
                sides = {"left": [px(a, 0, y)[3] for y in range(h)], "top": [px(a, x, 0)[3] for x in range(w)],
                         "right": [px(a, w - 1, y)[3] for y in range(h)], "bottom": [px(a, x, h - 1)[3] for x in range(w)]}
                for side, m in zip(("left", "top", "right", "bottom"), margins):
                    if m > 0 and THEMES[theme].shadow.blur > 0:   # a hard (blur 0) shadow ends exactly at the margin
                        with self.subTest(theme=theme, component=comp, side=side):
                            self.assertLessEqual(max(sides[side]), 12)

    def test_wide_blur_is_not_clipped_at_the_image_border(self):
        data = {"name": "soft", "colours": {"surface": "#445566", "border": "#778899", "accent": "#00ccff"},
                "shadow": {"dx": 0, "dy": 3, "blur": 12, "colour": "#000000", "alpha": 1.0}}
        theme = ft.parse_theme(data, "soft.json")
        for comp in ("button", "panel"):
            a = forge(theme, comp)
            w, h = a.width, a.height
            ring = [px(a, x, y)[3] for x in range(w) for y in (0, h - 1)] + [px(a, x, y)[3] for y in range(h) for x in (0, w - 1)]
            self.assertLessEqual(max(ring), 1, comp)
            self.assertGreater(max(px(a, w // 2, y)[3] for y in range(h - 1, h - 14, -1)), 20)  # shadow really there

    def test_states_differ_and_are_deterministic(self):
        for theme in SHIPPED:
            for comp in ("button", "slot", "input-field", "toggle-track"):
                hashes = set()
                for state in ("normal", "hover", "pressed", "disabled"):
                    a, b = forge(theme, comp, state), forge(theme, comp, state)
                    self.assertEqual(a.rgba, b.rgba)
                    hashes.add(hashlib.sha256(a.rgba).hexdigest())
                with self.subTest(theme=theme, component=comp):
                    self.assertEqual(len(hashes), 4)

    @staticmethod
    def luma_at(a, x, y):
        return fr.luma(tuple(float(v) for v in px(a, x, y)[:3]) + (1.0,))

    def test_hover_is_lighter_and_pressed_is_darker(self):
        for theme in ("flat-modern", "neon", "cartoon-outline"):
            n, h, p = (forge(theme, "button", s) for s in ("normal", "hover", "pressed"))
            cx, cy = n.width // 2, n.height // 2
            with self.subTest(theme=theme):
                self.assertGreater(self.luma_at(h, cx, cy), self.luma_at(n, cx, cy))
                self.assertLess(self.luma_at(p, cx, cy), self.luma_at(n, cx, cy))

    def test_disabled_is_desaturated(self):
        def sat(a):
            vals = []
            for y in range(a.height):
                for x in range(a.width):
                    r, g, b, al = px(a, x, y)
                    if al == 255:
                        vals.append(max(r, g, b) - min(r, g, b))
            return sum(vals) / len(vals)
        for theme in ("flat-modern", "cartoon-outline", "neon"):
            self.assertLess(sat(forge(theme, "button", "disabled")), sat(forge(theme, "button", "normal")) * 0.5)

    def test_pressed_flips_the_gradient(self):
        n, p = forge("neon", "button"), forge("neon", "button", "pressed")
        cx = n.width // 2
        top_n, bot_n = self.luma_at(n, cx, 14), self.luma_at(n, cx, n.height - 16)
        top_p, bot_p = self.luma_at(p, cx, 14), self.luma_at(p, cx, p.height - 16)
        self.assertGreater(top_n, bot_n)
        self.assertLess(top_p, bot_p)

    def test_toggle_on_uses_the_accent_colour(self):
        a = forge("flat-modern", "toggle-track", "on")
        r, g, b, al = px(a, a.width // 2, a.height // 2)
        accent = THEMES["flat-modern"].accent
        self.assertLess(abs(g - accent[1]), 40)
        self.assertGreater(b, r)

    def test_unknown_component_and_state(self):
        with self.assertRaises(slice_ui.UsageError):
            forge_ui.forge_asset(THEMES["neon"], "dropdown")
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "panel", "hover")
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "button", scale=9)

    def test_nine_slice_horizontal_stretch_reproduces_the_wide_asset(self):
        for theme in ("neon", "glass", "cartoon-outline", "flat-modern"):
            for comp in ("button", "panel", "slot", "input-field", "bar-track", "toggle-track"):
                c = forge_ui.COMPONENTS[comp]
                small = forge(theme, comp)
                wide = forge(theme, comp, size=(c.size[0] + 40, c.size[1]))
                stretched = slice_ui.stretch_nine_slice(small.rgba, small.width, small.height, small.insets,
                                                        wide.width, wide.height)
                diff = slice_ui.maxdiff(slice_ui.normalize_transparent(stretched),
                                        slice_ui.normalize_transparent(wide.rgba))
                with self.subTest(theme=theme, component=comp):
                    self.assertLessEqual(diff, 2)

    def test_insets_leave_a_centre_and_pills_use_a_one_pixel_vertical_centre(self):
        for theme in SHIPPED:
            for name, comp in forge_ui.COMPONENTS.items():
                for scale in (1, 2):
                    geo = forge_ui.compute_geometry(THEMES[theme], comp, None, scale)
                    w, h = geo.width * scale, geo.height * scale
                    i = geo.insets
                    with self.subTest(theme=theme, component=name, scale=scale):
                        self.assertLess(i.left + i.right, w)
                        self.assertLess(i.top + i.bottom, h)
                        if comp.shape == "pill":
                            self.assertEqual(h - i.top - i.bottom, 1)
                        if comp.stretch != "both":
                            self.assertLessEqual(h - i.top - i.bottom, 1 + scale)

    def test_small_size_warns_when_insets_have_to_shrink(self):
        geo = forge_ui.compute_geometry(THEMES["neon"], forge_ui.COMPONENTS["button"], (30, 20))
        self.assertTrue(any("smaller than the recommended minimum" in w for w in geo.warnings))
        self.assertLess(geo.insets.left + geo.insets.right, 30)

    def test_256_px_asset_is_fast(self):
        t0 = time.perf_counter()
        a = forge("neon", "panel", size=(256, 256))
        elapsed = time.perf_counter() - t0
        self.assertEqual((a.width, a.height), (256, 256))
        self.assertLess(elapsed, 3.0)
        t0 = time.perf_counter()
        forge("glass", "panel", size=(128, 128), scale=2)
        self.assertLess(time.perf_counter() - t0, 3.0)

    def test_outline_theme_has_a_dark_outer_ring(self):
        a = forge("cartoon-outline", "button")
        outline = THEMES["cartoon-outline"].outline
        # find the first opaque pixel going down the middle column: it must be the outline colour
        x = a.width // 2
        for y in range(a.height):
            if px(a, x, y)[3] == 255:
                col = px(a, x, y)[:3]
                break
        for got, want in zip(col, outline.colour[:3]):
            self.assertLess(abs(got - want), 6)


# ------------------------------------------------------------------------------------------------- kit + CLI

class KitCli(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = self._tmp.name
        self.addCleanup(self._tmp.cleanup)

    def manifest(self, out):
        with open(os.path.join(out, "kit_manifest.json"), "rb") as handle:
            return json.loads(handle.read().decode("utf-8"))

    def test_kit_writes_every_component_and_state(self):
        out = os.path.join(self.tmp, "kit")
        code, stdout, err = run_forge("--theme", "neon", "--kit", "--out", out)
        self.assertEqual(code, 0, err)
        files = fx.list_files(out)
        self.assertEqual(len(files), KIT_N + 1)
        self.assertIn("kit_manifest.json", files)
        for name in ("neon-button.png", "neon-button--hover.png", "neon-button--pressed.png", "neon-button--disabled.png",
                     "neon-toggle-track--on.png", "neon-input-field--pressed.png", "neon-panel.png"):
            self.assertIn(name, files)

    def test_names_are_kebab_case_and_within_48_characters(self):
        out = os.path.join(self.tmp, "kit")
        run_forge("--theme", "cartoon-outline", "--kit", "--out", out)
        for entry in self.manifest(out)["assets"]:
            with self.subTest(name=entry["name"]):
                self.assertRegex(entry["name"], r"^[a-z0-9]+(-[a-z0-9]+)*(--[a-z]+)?$")
                self.assertLessEqual(len(entry["name"]), 48)
                self.assertEqual(entry["file"], entry["name"] + ".png")

    def test_long_theme_name_is_cut_so_names_stay_short(self):
        theme = {"name": "a very very long theme name for a long kit", "colours": {
            "surface": "#445566", "border": "#778899", "accent": "#00ccff"}}
        path = os.path.join(self.tmp, "long.json")
        with open(path, "wb") as handle:
            handle.write(json.dumps(theme).encode("utf-8"))
        out = os.path.join(self.tmp, "kit")
        code, _o, err = run_forge("--theme", path, "--component", "toggle-track", "--out", out)
        self.assertEqual(code, 0, err)
        self.assertIn("longer than", err)
        for entry in self.manifest(out)["assets"]:
            self.assertLessEqual(len(entry["name"]), 48)

    def test_prefix_option_and_collision_free_names(self):
        out = os.path.join(self.tmp, "kit")
        code, _o, err = run_forge("--theme", "glass", "--component", "button,button", "--states", "normal,normal",
                                  "--prefix", "My Pretty Kit!", "--out", out)
        self.assertEqual(code, 0, err)
        names = [e["name"] for e in self.manifest(out)["assets"]]
        self.assertEqual(names, ["my-pretty-kit-button"])

    def test_manifest_schema(self):
        out = os.path.join(self.tmp, "kit")
        run_forge("--theme", "flat-modern", "--component", "button", "--states", "normal,pressed", "--scale", "2",
                  "--out", out)
        m = self.manifest(out)
        self.assertEqual(m["schema_version"], 1)
        for key in ("tool_version", "theme", "options", "components", "assets", "warnings"):
            self.assertIn(key, m)
        self.assertEqual(m["theme"]["name"], "flat-modern")
        self.assertEqual(len(m["assets"]), 2)
        for a in m["assets"]:
            self.assertEqual(set(a), {"name", "file", "component", "state", "width", "height", "pixel_ratio", "insets",
                                      "stretch", "slice_command", "roblox"})
            self.assertEqual((a["width"], a["height"], a["pixel_ratio"]), (192, 80, 2))
            self.assertEqual(set(a["insets"]), {"left", "right", "top", "bottom"})
            rb = a["roblox"]
            self.assertEqual(rb["ScaleType"], "Slice")
            self.assertEqual(rb["SliceScale"], 0.5)
            self.assertEqual(rb["SliceCenter"]["min"], {"x": a["insets"]["left"], "y": a["insets"]["top"]})
            self.assertEqual(rb["SliceCenter"]["max"], {"x": 192 - a["insets"]["right"], "y": 80 - a["insets"]["bottom"]})
            self.assertIn("Enum.ScaleType.Slice", rb["luau"])
            img = png_io.read_png(os.path.join(out, a["file"]))
            self.assertEqual((img.width, img.height), (192, 80))

    def test_slice_command_is_the_exact_slice_ui_command(self):
        out = os.path.join(self.tmp, "kit")
        run_forge("--theme", "neon", "--component", "button", "--states", "hover", "--scale", "2", "--out", out)
        entry = self.manifest(out)["assets"][0]
        tokens = shlex.split(entry["slice_command"])
        self.assertEqual(tokens[:3], ["python", "slice_ui.py", entry["file"]])
        argv = tokens[2:]
        argv[argv.index("--out") + 1] = os.path.join(self.tmp, "sliced")
        argv[0] = os.path.join(out, argv[0])
        code, stdout, err = fx.run_cli(slice_ui.main, argv)
        self.assertEqual(code, 0, err)
        self.assertEqual(err, "")
        values = os.path.join(self.tmp, "sliced", "slice_values--hover.json")
        with open(values, "rb") as handle:
            data = json.loads(handle.read().decode("utf-8"))
        self.assertEqual(data["insets"], entry["insets"])
        self.assertEqual(data["roblox"]["SliceScale"], entry["roblox"]["SliceScale"])
        self.assertEqual(data["roblox"]["SliceCenter"], entry["roblox"]["SliceCenter"])
        self.assertEqual(data["asset_name"], "neon-button")

    def test_two_runs_are_byte_identical(self):
        hashes = []
        for n in (1, 2):
            out = os.path.join(self.tmp, f"run{n}")
            self.assertEqual(run_forge("--theme", "glass", "--kit", "--scale", "2", "--out", out)[0], 0)
            hashes.append({f: hashlib.sha256(open(os.path.join(out, f), "rb").read()).hexdigest()
                           for f in fx.list_files(out)})
        self.assertEqual(hashes[0], hashes[1])
        self.assertEqual(len(hashes[0]), KIT_N + 1)

    def test_refuses_to_overwrite_and_force_backs_up(self):
        out = os.path.join(self.tmp, "kit")
        args = ["--theme", "neon", "--component", "panel", "--out", out]
        self.assertEqual(run_forge(*args)[0], 0)
        before = open(os.path.join(out, "neon-panel.png"), "rb").read()
        code, _o, err = run_forge(*args)
        self.assertEqual(code, 1)
        self.assertIn("refusing to overwrite", err)
        self.assertNotIn("--rename-on-collision", err)
        self.assertEqual(open(os.path.join(out, "neon-panel.png"), "rb").read(), before)
        code, o, err = run_forge(*args, "--force")
        self.assertEqual(code, 0, err)
        self.assertIn("backed up", o)
        backups = [f for f in fx.list_files(out) if f.startswith("forge_backup_")]
        self.assertEqual(len(backups), 2)

    def test_dry_run_writes_nothing_and_prints_the_manifest(self):
        out = os.path.join(self.tmp, "never")
        code, stdout, err = run_forge("--theme", "neon", "--kit", "--dry-run", "--size", "button=120x48")
        self.assertEqual(code, 0, err)
        self.assertFalse(os.path.exists(out))
        data = json.loads(stdout)
        button = [a for a in data["assets"] if a["component"] == "button"][0]
        self.assertEqual((button["width"], button["height"]), (120, 48))
        real = os.path.join(self.tmp, "real")
        run_forge("--theme", "neon", "--kit", "--size", "button=120x48", "--out", real)
        self.assertEqual(self.manifest(real), data)

    def test_size_applies_to_all_selected_components(self):
        code, stdout, err = run_forge("--theme", "glass", "--component", "button,slot", "--states", "normal",
                                      "--size", "100x50", "--dry-run")
        self.assertEqual(code, 0, err)
        self.assertEqual({(a["width"], a["height"]) for a in json.loads(stdout)["assets"]}, {(100, 50)})

    def test_exit_codes(self):
        out = os.path.join(self.tmp, "kit")
        self.assertEqual(run_forge("--theme", "neon", "--component", "dropdown", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "nope", "--kit", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "neon", "--kit")[0], 1)               # no --out
        self.assertEqual(run_forge("--theme", "neon", "--out", out)[0], 1)          # nothing chosen
        self.assertEqual(run_forge("--theme", "neon", "--kit", "--component", "panel", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "neon", "--component", "button", "--size", "9x", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "neon", "--component", "button", "--states", "sleeping", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "neon", "--component", "button", "--scale", "7", "--out", out)[0], 1)
        self.assertEqual(run_forge("--theme", "neon", "--component", "panel", "--states", "hover", "--out", out)[0], 1)
        self.assertFalse(os.path.exists(out))

    def test_strict_turns_warnings_into_exit_2(self):
        out = os.path.join(self.tmp, "kit")
        code, _o, err = run_forge("--theme", "neon", "--component", "button", "--size", "30x20", "--out", out, "--strict")
        self.assertEqual(code, 2)
        self.assertIn("warning:", err)
        out2 = os.path.join(self.tmp, "kit2")
        self.assertEqual(run_forge("--theme", "neon", "--component", "button", "--size", "30x20", "--out", out2)[0], 0)

    def test_skipped_state_is_a_warning(self):
        out = os.path.join(self.tmp, "kit")
        code, _o, err = run_forge("--theme", "neon", "--component", "button,panel", "--states", "hover", "--out", out)
        self.assertEqual(code, 0)
        self.assertIn("component 'panel' has no state 'hover'", err)
        self.assertEqual(len([a for a in self.manifest(out)["assets"]]), 1)

    def test_help_and_list(self):
        code, stdout, err = run_forge("--help")
        self.assertEqual(code, 0)
        self.assertIn("NOT in forge mode: no text and no fonts", stdout)
        self.assertIn("--scale", stdout)
        code, stdout, _e = run_forge("--list")
        self.assertEqual(code, 0)
        self.assertIn("input-field", stdout)
        self.assertIn("flat-modern", stdout)

    def test_subprocess_smoke(self):
        out = os.path.join(self.tmp, "sub")
        script = os.path.join(fx.SCRIPTS, "forge_ui.py")
        r = subprocess.run([sys.executable, script, "--theme", "flat-modern", "--component", "bar-fill", "--out", out],
                           capture_output=True, text=True, encoding="utf-8", timeout=120)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        self.assertTrue(os.path.isfile(os.path.join(out, "flat-modern-bar-fill.png")))

    def test_new_scripts_use_only_the_standard_library(self):
        stdlib = set(sys.stdlib_module_names)
        local = {"png_io", "slice_ui", "compare", "store_sizes", "forge_raster", "forge_theme", "forge_ui",
                 "verify_kit", "contact_sheet", "forge_icons"}
        for name in ("forge_raster.py", "forge_theme.py", "forge_ui.py", "verify_kit.py", "contact_sheet.py"):
            with open(os.path.join(fx.SCRIPTS, name), "rb") as handle:
                tree = ast.parse(handle.read().decode("utf-8"))
            for node in ast.walk(tree):
                mods = []
                if isinstance(node, ast.Import):
                    mods = [a.name.split(".")[0] for a in node.names]
                elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                    mods = [node.module.split(".")[0]]
                for mod in mods:
                    with self.subTest(script=name, module=mod):
                        self.assertTrue(mod in stdlib or mod in local, mod)


# ---------------------------------------------------------------------------- integration with Stage 1 tools

class Integration(unittest.TestCase):
    def kit(self, theme, scale=1):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        out = os.path.join(tmp.name, "kit")
        code, _o, err = run_forge("--theme", theme, "--kit", "--scale", str(scale), "--out", out)
        self.assertEqual(code, 0, err)
        self.assertEqual(err, "", "shipped themes must produce no warnings")
        return out

    def test_every_shipped_theme_component_and_state_passes_slice_and_compare(self):
        for theme in SHIPPED:
            with self.subTest(theme=theme):
                result = verify_kit.verify_kit(self.kit(theme))
                self.assertEqual(result["checked"], KIT_N)
                failed = [(r["name"], r["failures"]) for r in result["assets"] if not r["ok"]]
                self.assertEqual(failed, [])
                for r in result["assets"]:
                    if "icon_coverage_percent" in r:     # v0.3 glyph icons are fixed-size, never sliced
                        continue
                    self.assertEqual(r["native_max_diff"], 0)
                self.assertEqual(result["store_sizes_totals"]["files"], KIT_N)

    def test_scale_two_kit_passes_too(self):
        result = verify_kit.verify_kit(self.kit("cartoon-outline", 2))
        self.assertEqual([r["name"] for r in result["assets"] if not r["ok"]], [])

    def test_verify_kit_cli_and_report(self):
        out = self.kit("flat-modern")
        report = os.path.join(os.path.dirname(out), "report.json")
        code, stdout, err = fx.run_cli(verify_kit.main, [out, "--strict", "--report", report])
        self.assertEqual(code, 0, stdout + err)
        self.assertIn(f"{KIT_N}/{KIT_N} assets passed", stdout)
        with open(report, "rb") as handle:
            self.assertEqual(json.loads(handle.read().decode("utf-8"))["failed"], 0)

    def test_verify_kit_detects_a_broken_asset(self):
        out = self.kit("flat-modern")
        path = os.path.join(out, "flat-modern-button.png")
        img = png_io.read_png(path)
        data = bytearray(img.rgba)
        ins = [a for a in json.load(open(os.path.join(out, "kit_manifest.json"), encoding="utf-8"))["assets"]
               if a["name"] == "flat-modern-button"][0]["insets"]
        y = ins["top"] // 2
        for x in range(ins["left"], img.width - ins["right"]):      # stripes in the stretched top edge
            if x % 2:
                data[(y * img.width + x) * 4:(y * img.width + x) * 4 + 4] = b"\xff\x00\xff\xff"
        png_io.write_png(path, img.width, img.height, bytes(data))
        result = verify_kit.verify_kit(out)
        bad = [r for r in result["assets"] if not r["ok"]]
        self.assertEqual([r["name"] for r in bad], ["flat-modern-button"])
        self.assertEqual(fx.run_cli(verify_kit.main, [out, "--strict"])[0], 2)

    def test_native_rebuild_of_a_forged_asset_is_exact(self):
        out = self.kit("neon")
        entry = json.load(open(os.path.join(out, "kit_manifest.json"), encoding="utf-8"))["assets"][0]
        work = os.path.join(os.path.dirname(out), "work")
        r = verify_kit.verify_asset(out, entry, work, ["2x1"])
        self.assertEqual(r["native_max_diff"], 0)
        self.assertTrue(r["ok"], r["failures"])

    def test_halo_mean_mode_false_positive_and_nearest_mode(self):
        w = h = 8
        img = bytearray(w * h * 4)

        def put(x, y, rgba):
            img[(y * w + x) * 4:(y * w + x) * 4 + 4] = bytes(rgba)
        # corner pixel of a 1 px red border over a dark fill: anti-aliased red, half-opaque red neighbours
        put(2, 2, (255, 0, 0, 100))
        put(3, 2, (255, 0, 0, 200))
        put(2, 3, (255, 0, 0, 200))
        put(3, 3, (0, 0, 0, 255))
        mean = compare.halo_stats(bytes(img), w, h, 96, "mean")
        nearest = compare.halo_stats(bytes(img), w, h, 96, "nearest")
        self.assertGreaterEqual(mean["halo_pixels"], 1)
        self.assertEqual(nearest["halo_pixels"], 0)
        # a real white fringe around a dark shape is still flagged in both modes
        put(2, 2, (255, 255, 255, 100))
        put(3, 2, (0, 0, 0, 200))
        put(2, 3, (0, 0, 0, 200))
        self.assertEqual(compare.halo_stats(bytes(img), w, h, 96, "nearest")["halo_pixels"], 1)
        self.assertGreaterEqual(compare.halo_stats(bytes(img), w, h, 96, "mean")["halo_pixels"], 1)

    def test_contact_sheet_builds_a_png(self):
        out = self.kit("glass")
        sheet = os.path.join(os.path.dirname(out), "sheet.png")
        code, stdout, err = fx.run_cli(contact_sheet.main, [out, "--out", sheet])
        self.assertEqual(code, 0, err)
        img = png_io.read_png(sheet)
        self.assertGreater(img.height, 400)
        self.assertEqual(img.rgba[3::4].count(255), img.width * img.height)   # opaque background
        self.assertEqual(fx.run_cli(contact_sheet.main, [out, "--out", sheet])[0], 1)   # refuses to overwrite


if __name__ == "__main__":
    unittest.main()
