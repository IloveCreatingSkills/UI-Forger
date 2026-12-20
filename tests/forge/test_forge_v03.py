"""Tests for forge mode v0.3: shape primitives, glyph icons, the new components (title-plate, icon-button, slot-item,
badge-socket), the neon palette, manifest entries, the bridge to ui_kit.json and the icon sanity check in verify_kit."""
import ast
import colorsys
import hashlib
import json
import math
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import forge_icons  # noqa: E402
import forge_raster as fr  # noqa: E402
import forge_theme as ft  # noqa: E402
import forge_to_ui_kit as bridge  # noqa: E402
import forge_ui  # noqa: E402
import png_io  # noqa: E402
import slice_ui  # noqa: E402
import verify_kit  # noqa: E402

SHIPPED = ("flat-modern", "neon", "cartoon-outline", "glass")
THEMES = {name: ft.load_theme(name) for name in SHIPPED}
REQUIRED_ICONS = ("close", "plus", "minus", "check", "arrow-left", "arrow-right", "arrow-up", "arrow-down", "star",
                  "heart", "shield", "coin", "gear", "lock", "bolt", "home", "cart", "gift", "sword", "crosshair",
                  "info", "play")
NEW_BOX = ("title-plate", "icon-button", "slot-item", "badge-socket")
CUSTOM = {"name": "mini", "colours": {"surface": "#445566", "border": "#778899", "accent": "#00ccff"}}


def forge(theme="neon", component="button", state="normal", **kw):
    return forge_ui.forge_asset(THEMES[theme] if isinstance(theme, str) else theme, component, state, **kw)


def run_forge(*args):
    return fx.run_cli(forge_ui.main, list(args))


def alpha_of(rgba):
    return rgba[3::4]


def solid_percent(rgba):
    a = alpha_of(rgba)
    return 100.0 * sum(1 for v in a if v >= 128) / len(a)


def read_json(path):
    with open(path, "rb") as handle:
        return json.loads(handle.read().decode("utf-8"))


# ------------------------------------------------------------------------------------------ primitives

class ShapePrimitives(unittest.TestCase):
    def test_axis_aligned_polygon_is_exact(self):
        b = fr.ShapeBuilder(8, 6, 4)
        b.add_polygon([(2, 1), (6, 1), (6, 5), (2, 5)])
        m = b.to_mask()
        for y in range(6):
            for x in range(8):
                self.assertEqual(m.at(x, y), 255 if (2 <= x < 6 and 1 <= y < 5) else 0, (x, y))

    def test_half_covered_pixel(self):
        b = fr.ShapeBuilder(6, 4, 4)
        b.add_polygon([(1.5, 0), (5, 0), (5, 4), (1.5, 4)])
        m = b.to_mask()
        self.assertEqual((m.at(0, 1), m.at(1, 1), m.at(2, 1)), (0, 128, 255))

    def test_disc_area_is_close_to_pi_r_squared(self):
        b = fr.ShapeBuilder(40, 40, 4)
        b.add_circle(20, 20, 12)
        self.assertAlmostEqual(b.to_mask().total(), math.pi * 144, delta=3.0)

    def test_capsule_has_round_caps_and_right_area(self):
        b = fr.ShapeBuilder(60, 30, 4)
        b.add_capsule(10, 15, 50, 15, 5)
        m = b.to_mask()
        self.assertAlmostEqual(m.total(), 40 * 10 + math.pi * 25, delta=3.0)
        self.assertEqual(m.at(7, 15), 255)       # inside the left cap
        self.assertEqual(m.at(4, 15), 0)         # beyond the cap
        self.assertLess(m.at(5, 11), 40)        # the cap is round: the corner of a square cap would be filled

    def test_overlaps_are_a_union_not_a_sum(self):
        b = fr.ShapeBuilder(20, 20, 4)
        b.add_circle(10, 10, 6)
        b.add_circle(10, 10, 6)
        b.add_circle(10, 10, 3)
        one = fr.ShapeBuilder(20, 20, 4)
        one.add_circle(10, 10, 6)
        self.assertEqual(b.to_mask().rows, one.to_mask().rows)

    def test_polyline_joins_are_round(self):
        b = fr.ShapeBuilder(40, 40, 4)
        b.add_polyline([(8, 30), (8, 10), (30, 10)], 8)
        m = b.to_mask()
        self.assertEqual(m.at(8, 10), 255)
        self.assertLess(m.at(4, 6), 40)         # outer corner is rounded off (a mitre would fill it)

    def test_nonzero_and_evenodd_differ_for_a_self_overlapping_polygon(self):
        square = [(1, 1), (11, 1), (11, 11), (1, 11)]
        inner = [(4, 4), (8, 4), (8, 8), (4, 8)]
        pts = square + inner                       # same winding: nonzero fills the inside, even-odd leaves a hole
        nz, eo = fr.ShapeBuilder(12, 12, 4), fr.ShapeBuilder(12, 12, 4)
        nz.add_polygon(pts)
        eo.add_polygon(pts, "evenodd")
        self.assertEqual(nz.to_mask().at(6, 6), 255)
        self.assertEqual(eo.to_mask().at(6, 6), 0)
        with self.assertRaises(ValueError):
            nz.add_polygon(pts, "sideways")

    def test_mirror_symmetry(self):
        b = fr.ShapeBuilder(40, 40, 4)
        b.add_polyline([(6, 10), (20, 30), (34, 10)], 5)
        m = b.to_mask()
        for y in range(40):
            self.assertEqual(m.rows[y], m.rows[y][::-1], y)

    def test_stroke_width_scales_with_size(self):
        def area(scale):
            b = fr.ShapeBuilder(64 * scale, 64 * scale, 4)
            b.add_polyline([(10 * scale, 32 * scale), (54 * scale, 32 * scale)], 5.5 * scale)
            return b.to_mask().total() / (scale * scale)
        self.assertAlmostEqual(area(1), area(2), delta=area(1) * 0.03)
        self.assertAlmostEqual(area(1), area(3), delta=area(1) * 0.03)

    def test_union_bounds_and_arc_points(self):
        a = fr.Mask(4, 2, [b"\xff\x00\x00\x00", bytes(4)])
        b = fr.Mask(4, 2, [bytes(4), b"\x00\x00\x80\x00"])
        u = fr.mask_union(a, b)
        self.assertEqual((u.at(0, 0), u.at(2, 1)), (255, 128))
        self.assertEqual(fr.mask_bounds(u), (0, 0, 3, 2))
        self.assertIsNone(fr.mask_bounds(fr.Mask.empty(3, 3)))
        pts = fr.arc_points(0, 0, 10, 0, 90, 9)
        self.assertEqual(len(pts), 10)
        self.assertAlmostEqual(pts[0][0], 10)
        self.assertAlmostEqual(pts[-1][1], 10)

    def test_empty_and_degenerate_shapes_do_not_crash(self):
        b = fr.ShapeBuilder(10, 10, 4)
        b.add_polygon([(1, 1), (5, 5)])
        b.add_polyline([], 3)
        b.add_capsule(2, 2, 2, 2, 0)
        b.add_polyline([(5, 5)], 4)
        self.assertGreater(b.to_mask().total(), 5)


# ---------------------------------------------------------------------------------------------- icons

class Icons(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.icons = {t: {n: forge(t, "icon-" + n) for n in forge_icons.ICON_NAMES} for t in SHIPPED}

    def test_the_required_icon_set_exists(self):
        self.assertEqual(set(REQUIRED_ICONS), set(forge_icons.ICON_NAMES))
        self.assertEqual(len(forge_icons.ICON_NAMES), 22)
        for n in REQUIRED_ICONS:
            self.assertIn("icon-" + n, forge_ui.COMPONENTS)

    def test_every_icon_renders_in_every_theme_at_64px(self):
        for t in SHIPPED:
            for n, a in self.icons[t].items():
                with self.subTest(theme=t, icon=n):
                    self.assertEqual((a.width, a.height, a.pixel_ratio), (64, 64, 1))
                    self.assertEqual(len(a.rgba), 64 * 64 * 4)

    def test_icons_are_not_blank_and_not_solid_blocks(self):
        for t in SHIPPED:
            for n, a in self.icons[t].items():
                with self.subTest(theme=t, icon=n):
                    alpha = alpha_of(a.rgba)
                    self.assertGreater(max(alpha), 240)
                    self.assertGreater(alpha.count(0), 64 * 64 * 0.3)
                    self.assertTrue(3.0 <= solid_percent(a.rgba) <= 60.0, solid_percent(a.rgba))

    def test_rendering_is_deterministic(self):
        for t in ("neon", "cartoon-outline"):
            for n in ("coin", "gear", "heart", "sword"):
                with self.subTest(theme=t, icon=n):
                    self.assertEqual(forge(t, "icon-" + n).rgba, self.icons[t][n].rgba)

    def test_all_icons_differ_from_each_other(self):
        for t in SHIPPED:
            hashes = {hashlib.sha256(a.rgba).hexdigest() for a in self.icons[t].values()}
            self.assertEqual(len(hashes), 22, t)

    def test_themes_differ_for_the_same_icon(self):
        for n in ("coin", "close", "star"):
            hashes = {hashlib.sha256(self.icons[t][n].rgba).hexdigest() for t in SHIPPED}
            self.assertEqual(len(hashes), 4, n)

    def test_scale_2_and_3(self):
        for n in ("close", "coin", "gear"):
            for scale in (2, 3):
                with self.subTest(icon=n, scale=scale):
                    a = forge("flat-modern", "icon-" + n, scale=scale)
                    self.assertEqual((a.width, a.height, a.pixel_ratio), (64 * scale, 64 * scale, scale))
                    # the glyph covers about the same share of the image at every scale (strokes scale with size)
                    self.assertAlmostEqual(solid_percent(a.rgba), solid_percent(self.icons["flat-modern"][n].rgba),
                                           delta=2.5)

    def test_scale_2_for_every_icon_and_theme_is_not_blank(self):
        for t in SHIPPED:
            for n in forge_icons.ICON_NAMES:
                a = forge(t, "icon-" + n, scale=2)
                with self.subTest(theme=t, icon=n):
                    self.assertEqual(len(a.rgba), 128 * 128 * 4)
                    self.assertGreater(solid_percent(a.rgba), 3.0)

    def test_readable_at_32px(self):
        # Proxy for "still readable when shrunk": the half-size copy keeps enough solid pixels, and the shrunk icons
        # are still all different from each other (an icon that turns into a blob would match another blob).
        for t in SHIPPED:
            small = {}
            for n, a in self.icons[t].items():
                half = forge_icons._box_half(a.rgba, 64)
                small[n] = half
                with self.subTest(theme=t, icon=n):
                    self.assertEqual(len(half), 32 * 32 * 4)
                    solid = sum(1 for v in alpha_of(half) if v >= 128)
                    self.assertGreaterEqual(solid, 40)
                    self.assertLessEqual(solid, 32 * 32 * 0.6)
            names = list(small)
            for i, a in enumerate(names):
                for b in names[i + 1:]:
                    diff = sum(abs(x - y) for x, y in zip(alpha_of(small[a]), alpha_of(small[b]))) / 1024.0
                    with self.subTest(theme=t, pair=(a, b)):
                        self.assertGreater(diff, 8.0)

    def test_glyphs_stay_inside_the_safe_area(self):
        for n in forge_icons.ICON_NAMES:
            b = fr.mask_bounds(forge_icons.pen_for(n).mask(128, 2.0, 2, "all"))
            with self.subTest(icon=n):
                self.assertGreaterEqual(b[0] / 2.0, 7.9)
                self.assertGreaterEqual(b[1] / 2.0, 7.9)
                self.assertLessEqual(b[2] / 2.0, 56.1)
                self.assertLessEqual(b[3] / 2.0, 56.1)

    def test_glow_and_shadow_stay_inside_the_image(self):
        for t in SHIPPED:
            for n, a in self.icons[t].items():
                ring = [alpha_of(a.rgba)[y * 64 + x] for y in range(64) for x in range(64)
                        if x in (0, 63) or y in (0, 63)]
                with self.subTest(theme=t, icon=n):
                    self.assertLessEqual(max(ring), 12)

    def test_flat_modern_icon_is_plain_accent_colour(self):
        a = self.icons["flat-modern"]["plus"]
        i = (32 * 64 + 32) * 4
        accent = THEMES["flat-modern"].accent
        for got, want in zip(a.rgba[i:i + 3], accent[:3]):
            self.assertLess(abs(got - want), 6)

    def test_cartoon_icon_has_a_dark_outline_and_light_glyph(self):
        a = self.icons["cartoon-outline"]["plus"]
        outline = THEMES["cartoon-outline"].outline.colour
        # walk along the middle row from the left: first opaque-ish pixel is the outline colour, then the glyph
        row = [tuple(a.rgba[(32 * 64 + x) * 4:(32 * 64 + x) * 4 + 4]) for x in range(64)]
        first = next(p for p in row if p[3] >= 250)
        for got, want in zip(first[:3], outline[:3]):
            self.assertLess(abs(got - want), 12)
        centre = row[32]
        self.assertGreater(min(centre[:3]), 200)         # white-ish glyph

    def test_neon_icon_has_a_halo_and_a_bright_core(self):
        a = self.icons["neon"]["minus"]       # a horizontal bar centred at y = 32
        alpha = alpha_of(a.rgba)
        self.assertTrue(any(0 < alpha[y * 64 + 32] < 120 for y in range(24, 29)))     # halo above the bar
        centre = a.rgba[(32 * 64 + 32) * 4:(32 * 64 + 32) * 4 + 3]
        edge = a.rgba[(30 * 64 + 32) * 4:(30 * 64 + 32) * 4 + 3]
        self.assertGreaterEqual(sum(centre), sum(edge))
        self.assertGreater(centre[0], THEMES["neon"].accent[0] + 40)     # lighter than the plain accent

    def test_glass_icon_has_a_top_highlight(self):
        a = self.icons["glass"]["minus"]
        top = a.rgba[(30 * 64 + 32) * 4:(30 * 64 + 32) * 4 + 3]
        mid = a.rgba[(33 * 64 + 32) * 4:(33 * 64 + 32) * 4 + 3]
        self.assertGreater(sum(top), sum(mid) - 1)

    def test_icon_colour_key_and_fallback(self):
        data = json.loads(json.dumps(CUSTOM))
        plain = ft.parse_theme(json.loads(json.dumps(data)), "t.json")
        self.assertEqual(plain.icon, plain.accent)                       # fallback
        data["colours"]["icon"] = "#ff0000"
        red = ft.parse_theme(data, "t.json")
        self.assertEqual(red.warnings, [])
        self.assertEqual(red.icon, (255.0, 0.0, 0.0, 1.0))
        a, b = forge(plain, "icon-plus"), forge(red, "icon-plus")
        i = (32 * 64 + 32) * 4
        self.assertGreater(b.rgba[i], 200)
        self.assertLess(b.rgba[i + 2], 60)
        self.assertGreater(a.rgba[i + 2], 150)                            # accent #00ccff is blue-ish

    def test_custom_theme_without_effects_works(self):
        theme = ft.parse_theme(json.loads(json.dumps(CUSTOM)), "t.json")
        for n in forge_icons.ICON_NAMES:
            a = forge(theme, "icon-" + n)
            self.assertTrue(3.0 <= solid_percent(a.rgba) <= 60.0, n)

    def test_icons_are_fixed_size(self):
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "icon-coin", size=(40, 40))
        a = forge("neon", "icon-coin", size=(64, 64))
        self.assertEqual((a.width, a.height), (64, 64))
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "icon-coin", "hover")
        with self.assertRaises(slice_ui.UsageError):
            forge_icons.pen_for("teapot")

    def test_icon_cli_writes_pngs_and_a_sheet(self):
        with tempfile.TemporaryDirectory() as tmp:
            out, sheet = os.path.join(tmp, "icons"), os.path.join(tmp, "sheet.png")
            code, stdout, err = fx.run_cli(forge_icons.main, ["--theme", "glass", "--out", out, "--sheet", sheet,
                                                              "--only", "coin,star"])
            self.assertEqual(code, 0, err)
            self.assertEqual(sorted(os.listdir(out)), ["glass-icon-coin.png", "glass-icon-star.png"])
            img = png_io.read_png(sheet)
            self.assertGreater(img.width, 100)
            self.assertEqual(fx.run_cli(forge_icons.main, ["--theme", "glass", "--out", out, "--only", "coin"])[0], 1)
            self.assertEqual(fx.run_cli(forge_icons.main, ["--theme", "glass", "--only", "teapot"])[0], 1)


# ------------------------------------------------------------------------------------- new components

class NewComponents(unittest.TestCase):
    def test_components_exist_with_the_documented_states(self):
        c = forge_ui.COMPONENTS
        self.assertEqual(c["title-plate"].states, ("normal",))
        self.assertEqual(c["title-plate"].stretch, "horizontal")
        self.assertEqual(c["icon-button"].states, ("normal", "hover", "pressed", "disabled"))
        self.assertEqual(c["icon-button"].stretch, "both")
        self.assertEqual(c["slot-item"].states, ("normal", "hover", "pressed", "selected", "disabled"))
        self.assertEqual(c["slot-item"].stretch, "both")
        self.assertEqual(c["badge-socket"].stretch, "none")
        self.assertEqual(c["slot"].states, ("normal", "hover", "pressed", "disabled"))   # the plain slot is unchanged

    def test_sizes_and_scales(self):
        for t in SHIPPED:
            for name in NEW_BOX:
                comp = forge_ui.COMPONENTS[name]
                for scale in (1, 2):
                    a = forge(t, name, scale=scale)
                    with self.subTest(theme=t, component=name, scale=scale):
                        self.assertEqual((a.width, a.height), (comp.size[0] * scale, comp.size[1] * scale))
                        self.assertEqual(len(a.rgba), a.width * a.height * 4)

    def test_states_differ_and_are_deterministic(self):
        for t in SHIPPED:
            for name in ("icon-button", "slot-item", "badge-socket", "title-plate"):
                hashes = set()
                states = forge_ui.COMPONENTS[name].states
                for s in states:
                    a, b = forge(t, name, s), forge(t, name, s)
                    self.assertEqual(a.rgba, b.rgba)
                    hashes.add(hashlib.sha256(a.rgba).hexdigest())
                with self.subTest(theme=t, component=name):
                    self.assertEqual(len(hashes), len(states))

    def test_slot_item_is_richer_than_the_plain_slot(self):
        for t in SHIPPED:
            plain, item = forge(t, "slot"), forge(t, "slot-item")
            self.assertNotEqual(plain.rgba, item.rgba)

    def test_slot_item_has_corner_ticks_inside_the_corner(self):
        # the tick pixels are brighter than the vignetted well just next to them, only near the corners
        a = forge("neon", "slot-item")

        def luma(x, y):
            i = (y * a.width + x) * 4
            return sum(a.rgba[i:i + 3])
        found = any(luma(x, y) > luma(x + 4, y + 4) + 40 for x in range(4, 16) for y in range(4, 16))
        self.assertTrue(found)
        self.assertLess(abs(luma(32, 12) - luma(32, 14)), 60)     # nothing tick-like along the middle of the edge

    def test_selected_slot_item_has_an_accent_border_and_pressed_does_not(self):
        accent = THEMES["neon"].accent
        sel, pre = forge("neon", "slot-item", "selected"), forge("neon", "slot-item", "pressed")
        i = (32 * sel.width + 1) * 4          # a pixel in the left border ring, middle row
        for got, want in zip(sel.rgba[i:i + 3], accent[:3]):
            self.assertLess(abs(got - want), 70)
        self.assertLess(pre.rgba[i], sel.rgba[i])         # the pressed border is dark, not the cyan accent
        self.assertNotEqual(sel.rgba, forge("neon", "slot-item").rgba)

    def test_selected_is_only_valid_for_slot_item(self):
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "button", "selected")
        with self.assertRaises(slice_ui.UsageError):
            forge("neon", "slot", "selected")
        code, _o, err = run_forge("--theme", "neon", "--component", "slot-item,button", "--states", "selected",
                                  "--dry-run")
        self.assertEqual(code, 0, err)
        self.assertIn("component 'button' has no state 'selected'", err)

    def test_icon_button_has_no_glyph_baked_in(self):
        for t in SHIPPED:
            a = forge(t, "icon-button")
            # the centre area is the plain face (a vertical gradient at most): every row is one flat colour there,
            # and the whole 13 x 13 patch stays close to its middle pixel (a baked-in glyph would break both)
            cx, cy = a.width // 2, a.height // 2
            ref = a.rgba[(cy * a.width + cx) * 4:(cy * a.width + cx) * 4 + 4]
            for y in range(cy - 6, cy + 7):
                row0 = a.rgba[(y * a.width + cx) * 4:(y * a.width + cx) * 4 + 4]
                for x in range(cx - 6, cx + 7):
                    i = (y * a.width + x) * 4
                    for got, want, base in zip(a.rgba[i:i + 4], row0, ref):
                        self.assertLessEqual(abs(got - want), 1, (t, x, y))
                        self.assertLessEqual(abs(got - base), 10, (t, x, y))

    def test_title_plate_keeps_one_pixel_vertical_centre_and_rivets_stay_in_the_ends(self):
        for t in SHIPPED:
            for scale in (1, 2):
                a = forge(t, "title-plate", scale=scale)
                with self.subTest(theme=t, scale=scale):
                    self.assertEqual(a.height - a.insets.top - a.insets.bottom, 1)
                    self.assertGreater(a.insets.left, 8 * scale)

    def test_stretching_horizontally_reproduces_the_wide_asset(self):
        for t in SHIPPED:
            for name in ("title-plate", "icon-button", "slot-item"):
                for state in forge_ui.COMPONENTS[name].states:
                    c = forge_ui.COMPONENTS[name]
                    small = forge(t, name, state)
                    wide = forge(t, name, state, size=(c.size[0] + 40, c.size[1]))
                    stretched = slice_ui.stretch_nine_slice(small.rgba, small.width, small.height, small.insets,
                                                            wide.width, wide.height)
                    diff = slice_ui.maxdiff(slice_ui.normalize_transparent(stretched),
                                            slice_ui.normalize_transparent(wide.rgba))
                    with self.subTest(theme=t, component=name, state=state):
                        self.assertLessEqual(diff, 3)

    def test_both_axis_stretch_of_slot_item(self):
        for t in SHIPPED:
            for name in ("slot-item",):      # the icon-button face has a vertical gradient: it only stretches wide
                c = forge_ui.COMPONENTS[name]
                small = forge(t, name)
                big = forge(t, name, size=(c.size[0] + 30, c.size[1] + 30))
                stretched = slice_ui.stretch_nine_slice(small.rgba, small.width, small.height, small.insets,
                                                        big.width, big.height)
                diff = slice_ui.maxdiff(slice_ui.normalize_transparent(stretched),
                                        slice_ui.normalize_transparent(big.rgba))
                with self.subTest(theme=t, component=name):
                    self.assertLessEqual(diff, 3)

    def test_badge_socket_is_a_round_fixed_piece(self):
        for t in SHIPPED:
            a = forge(t, "badge-socket")
            self.assertEqual(a.height - a.insets.top - a.insets.bottom, 1)
            # the corners of the image are transparent (round shape) and the centre is opaque
            self.assertEqual(a.rgba[3], 0)
            self.assertGreater(a.rgba[((a.height // 2) * a.width + a.width // 2) * 4 + 3], 0)

    def test_old_components_are_unchanged_in_name_and_default_size(self):
        want = {"button": (96, 40), "panel": (128, 128), "bar-track": (128, 24), "bar-fill": (128, 24),
                "toggle-track": (64, 32), "toggle-knob": (28, 28), "slot": (64, 64), "input-field": (160, 40)}
        for name, size in want.items():
            self.assertEqual(forge_ui.COMPONENTS[name].size, size)
        self.assertEqual(forge_ui.LEGACY_COMPONENTS, tuple(want))
        self.assertEqual(sum(len(forge_ui.COMPONENTS[n].states) for n in want), 24)
        self.assertEqual(sum(len(c.states) for c in forge_ui.COMPONENTS.values()), 58)

    def test_shipped_themes_forge_without_warnings(self):
        for t in SHIPPED:
            code, _o, err = run_forge("--theme", t, "--component", ",".join(NEW_BOX), "--dry-run", "--strict")
            self.assertEqual((code, err), (0, ""), t)


# ------------------------------------------------------------------------------------------ neon palette

class NeonPalette(unittest.TestCase):
    @staticmethod
    def hsv(c):
        return colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)

    def test_panel_wells_and_face_are_dark_blue(self):
        neon = THEMES["neon"]
        for label, colour in (("panel", neon.panel), ("well", neon.well), ("surface", neon.surface),
                              ("gradient top", neon.gradient[0]), ("gradient bottom", neon.gradient[1])):
            h, s, v = self.hsv(colour)
            with self.subTest(colour=label):
                self.assertTrue(205 <= h * 360 <= 235, f"hue {h * 360:.0f}")
                self.assertGreaterEqual(s, 0.6)
                self.assertLessEqual(v, 0.75)
                self.assertGreater(colour[2], colour[1] + 15)
                self.assertGreater(colour[1], colour[0])       # more green than red: azure blue, not purple

    def test_panel_and_wells_stay_dark(self):
        neon = THEMES["neon"]
        self.assertLess(fr.luma(neon.panel), 45)
        self.assertLess(fr.luma(neon.well), 30)

    def test_rendered_panel_centre_is_blue(self):
        a = forge("neon", "panel")
        i = ((a.height // 2) * a.width + a.width // 2) * 4
        r, g, b = a.rgba[i:i + 3]
        self.assertGreater(b, g)
        self.assertGreater(b, 2 * r)

    def test_template_documents_the_icon_colour_and_loads_cleanly(self):
        theme = ft.load_theme(os.path.join(fx.SCRIPTS, "themes", "_template.json"))
        self.assertEqual(theme.warnings, [])
        self.assertIn("icon", theme.colours)

    def test_neon_keeps_cyan_border_and_accent(self):
        neon = THEMES["neon"]
        self.assertEqual(fr.to_hex(neon.border), "#22e6ff")
        self.assertEqual(fr.to_hex(neon.accent), "#22e6ff")


# ------------------------------------------------------------------------ kit, manifest and the bridge

class KitAndManifest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="v03_")
        cls.kit = os.path.join(cls.tmp, "kit")
        code, _o, err = run_forge("--theme", "neon", "--kit", "--out", cls.kit)
        assert code == 0 and err == "", err
        cls.manifest = read_json(os.path.join(cls.kit, "kit_manifest.json"))
        cls.assets = {a["name"]: a for a in cls.manifest["assets"]}

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_kit_holds_58_assets_and_the_manifest(self):
        self.assertEqual(len(self.manifest["assets"]), 58)
        self.assertEqual(len(fx.list_files(self.kit)), 59)
        self.assertEqual(self.manifest["tool_version"], "0.3.0")

    def test_icon_entries_are_fixed_size_pieces_without_slice_values(self):
        icons = [a for a in self.manifest["assets"] if a.get("kind") == "icon"]
        self.assertEqual(len(icons), 22)
        for a in icons:
            with self.subTest(icon=a["name"]):
                self.assertEqual(set(a), {"name", "file", "component", "state", "kind", "width", "height",
                                          "pixel_ratio", "stretch", "roblox"})
                self.assertEqual(a["stretch"], "none")
                self.assertEqual((a["width"], a["height"]), (64, 64))
                self.assertRegex(a["name"], r"^neon-icon-[a-z-]+$")
                self.assertEqual(a["file"], a["name"] + ".png")
                self.assertNotIn("SliceCenter", a["roblox"])
                self.assertEqual(a["roblox"]["ScaleType"], "Fit")
                self.assertIn("ImageLabel", a["roblox"]["luau"])
                self.assertNotIn("Slice", a["roblox"]["luau"])

    def test_new_stretchable_entries_have_insets_and_roblox_slice_values(self):
        for name, stretch in (("neon-title-plate", "horizontal"), ("neon-icon-button", "both"),
                              ("neon-icon-button--hover", "both"), ("neon-slot-item--selected", "both")):
            a = self.assets[name]
            with self.subTest(asset=name):
                self.assertEqual(a["stretch"], stretch)
                i = a["insets"]
                self.assertEqual(a["roblox"]["SliceCenter"]["min"], {"x": i["left"], "y": i["top"]})
                self.assertEqual(a["roblox"]["SliceCenter"]["max"],
                                 {"x": a["width"] - i["right"], "y": a["height"] - i["bottom"]})
                self.assertIn("slice_ui.py", a["slice_command"])
                self.assertNotIn("kind", a)
        self.assertEqual(self.assets["neon-badge-socket"]["stretch"], "none")

    def test_state_names_in_files(self):
        for n in ("neon-slot-item", "neon-slot-item--hover", "neon-slot-item--pressed", "neon-slot-item--selected",
                  "neon-slot-item--disabled", "neon-badge-socket--disabled", "neon-title-plate"):
            self.assertTrue(os.path.isfile(os.path.join(self.kit, n + ".png")), n)

    def test_every_name_is_kebab_case_and_short(self):
        for name in self.assets:
            self.assertRegex(name, r"^[a-z0-9]+(-[a-z0-9]+)*(--[a-z]+)?$")
            self.assertLessEqual(len(name), 48)

    def test_no_icons_and_classic_flags(self):
        out = os.path.join(self.tmp, "noicons")
        self.assertEqual(run_forge("--theme", "neon", "--kit", "--no-icons", "--out", out)[0], 0)
        m = read_json(os.path.join(out, "kit_manifest.json"))
        self.assertEqual(len(m["assets"]), 36)
        self.assertFalse([a for a in m["assets"] if a.get("kind") == "icon"])
        out2 = os.path.join(self.tmp, "classic")
        self.assertEqual(run_forge("--theme", "neon", "--kit", "--classic", "--out", out2)[0], 0)
        m2 = read_json(os.path.join(out2, "kit_manifest.json"))
        self.assertEqual(len(m2["assets"]), 24)
        self.assertEqual({a["component"] for a in m2["assets"]}, set(forge_ui.LEGACY_COMPONENTS))
        self.assertEqual(run_forge("--theme", "neon", "--component", "button", "--classic", "--out",
                                   os.path.join(self.tmp, "x"))[0], 1)

    def test_classic_kit_files_match_the_same_assets_of_the_full_kit(self):
        out = os.path.join(self.tmp, "classic2")
        run_forge("--theme", "flat-modern", "--kit", "--classic", "--out", out)
        full = os.path.join(self.tmp, "full2")
        run_forge("--theme", "flat-modern", "--kit", "--out", full)
        for f in fx.list_files(out):
            if f.endswith(".png"):
                with open(os.path.join(out, f), "rb") as a, open(os.path.join(full, f), "rb") as b:
                    self.assertEqual(a.read(), b.read(), f)

    def test_component_selection_for_icons(self):
        out = os.path.join(self.tmp, "icons")
        code, _o, err = run_forge("--theme", "glass", "--component", "icons", "--size", "100x50", "--out", out)
        self.assertEqual(code, 0, err)
        self.assertEqual(len([f for f in fx.list_files(out) if f.endswith(".png")]), 22)
        one = os.path.join(self.tmp, "one")
        self.assertEqual(run_forge("--theme", "glass", "--component", "icon-coin,badge-socket", "--out", one)[0], 0)
        self.assertEqual(sorted(f for f in fx.list_files(one) if f.endswith(".png")),
                         ["glass-badge-socket--disabled.png", "glass-badge-socket.png", "glass-icon-coin.png"])
        self.assertEqual(run_forge("--theme", "glass", "--component", "icon-coin", "--size", "icon-coin=40x40",
                                   "--out", os.path.join(self.tmp, "bad"))[0], 1)
        self.assertEqual(run_forge("--theme", "glass", "--component", "icon-teapot", "--out",
                                   os.path.join(self.tmp, "bad2"))[0], 1)

    def test_list_mentions_the_new_pieces(self):
        code, out, _e = run_forge("--list")
        self.assertEqual(code, 0)
        for word in ("title-plate", "icon-button", "slot-item", "badge-socket", "icon-<name>", "crosshair"):
            self.assertIn(word, out)

    def test_scale_two_icon_entry(self):
        out = os.path.join(self.tmp, "x2")
        self.assertEqual(run_forge("--theme", "cartoon-outline", "--component", "icon-star,title-plate", "--scale", "2",
                                   "--out", out)[0], 0)
        m = {a["name"]: a for a in read_json(os.path.join(out, "kit_manifest.json"))["assets"]}
        self.assertEqual((m["cartoon-outline-icon-star"]["width"], m["cartoon-outline-icon-star"]["pixel_ratio"]),
                         (128, 2))
        self.assertIn("UDim2.fromOffset(64, 64)", m["cartoon-outline-icon-star"]["roblox"]["luau"])
        self.assertEqual(m["cartoon-outline-title-plate"]["roblox"]["SliceScale"], 0.5)


class BridgeForNewPieces(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="v03b_")
        cls.kit = os.path.join(cls.tmp, "kit")
        code, _o, err = run_forge("--theme", "glass", "--kit", "--out", cls.kit)
        assert code == 0, err
        assert fx.run_cli(bridge.main, [cls.kit])[0] == 0
        cls.ui = read_json(os.path.join(cls.kit, "ui_kit.json"))
        cls.manifest = read_json(os.path.join(cls.kit, "kit_manifest.json"))
        cls.pieces = {p["name"]: p for p in cls.ui["pieces"]}

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_one_piece_per_asset(self):
        self.assertEqual(len(self.ui["pieces"]), 58)
        self.assertEqual([p["name"] for p in self.ui["pieces"]], [a["name"] for a in self.manifest["assets"]])

    def test_icons_have_no_slice_values(self):
        icons = [p for p in self.ui["pieces"] if p.get("kind") == "icon"]
        self.assertEqual(len(icons), 22)
        for p in icons:
            with self.subTest(icon=p["name"]):
                self.assertNotIn("nine_slice_LTRB", p)
                self.assertNotIn("engines", p)
                self.assertEqual(p["stretch"], "none")
                self.assertEqual(p["size"], [64, 64])
                self.assertEqual(p["component"], p["name"][len("glass-"):])

    def test_new_stretchable_pieces_have_margins_matching_the_manifest(self):
        for a in self.manifest["assets"]:
            if a["component"] in NEW_BOX and a["stretch"] != "none":
                p, i = self.pieces[a["name"]], a["insets"]
                with self.subTest(piece=a["name"]):
                    self.assertEqual(p["nine_slice_LTRB"], [i["left"], i["top"], i["right"], i["bottom"]])
                    self.assertEqual(p["engines"]["roblox_SliceCenter"],
                                     f"Rect.new({i['left']}, {i['top']}, {a['width'] - i['right']}, "
                                     f"{a['height'] - i['bottom']})")
        self.assertNotIn("nine_slice_LTRB", self.pieces["glass-badge-socket"])
        self.assertEqual(self.pieces["glass-slot-item--selected"]["state"], "selected")
        self.assertEqual(self.pieces["glass-title-plate"]["stretch"], "horizontal")

    def test_sizes_are_checked_against_png_headers(self):
        for p in self.ui["pieces"]:
            info = png_io.read_png_info(os.path.join(self.kit, p["file"]))
            self.assertEqual([info.width, info.height], p["size"])

    def test_old_kit_without_new_pieces_still_converts(self):
        out = os.path.join(self.tmp, "classic")
        self.assertEqual(run_forge("--theme", "neon", "--kit", "--classic", "--out", out)[0], 0)
        self.assertEqual(fx.run_cli(bridge.main, [out])[0], 0)
        ui = read_json(os.path.join(out, "ui_kit.json"))
        self.assertEqual(len(ui["pieces"]), 24)
        self.assertFalse([p for p in ui["pieces"] if "kind" in p])

    def test_2x_icons_keep_pixel_ratio_but_have_no_engine_block(self):
        out = os.path.join(self.tmp, "x2")
        run_forge("--theme", "neon", "--component", "icon-coin,slot-item", "--states", "normal", "--scale", "2",
                  "--out", out)
        fx.run_cli(bridge.main, [out])
        pieces = {p["name"]: p for p in read_json(os.path.join(out, "ui_kit.json"))["pieces"]}
        self.assertEqual(pieces["neon-icon-coin"]["pixel_ratio"], 2)
        self.assertNotIn("engines", pieces["neon-icon-coin"])
        self.assertEqual(pieces["neon-slot-item"]["engines"]["roblox_SliceScale"], 0.5)


# ------------------------------------------------------------------------------------------ verify_kit

class VerifyNewPieces(unittest.TestCase):
    def kit(self, theme="flat-modern", *extra):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        out = os.path.join(tmp.name, "kit")
        code, _o, err = run_forge("--theme", theme, "--kit", "--out", out, *extra)
        self.assertEqual(code, 0, err)
        return out

    def test_new_stretchable_pieces_pass_with_an_exact_native_rebuild(self):
        for theme in SHIPPED:
            out = self.kit(theme)
            result = verify_kit.verify_kit(out)
            by_name = {r["name"]: r for r in result["assets"]}
            with self.subTest(theme=theme):
                self.assertEqual(result["failed"], 0, [(r["name"], r["failures"]) for r in result["assets"]
                                                       if not r["ok"]])
                for name, r in by_name.items():
                    if any(k in name for k in ("title-plate", "icon-button", "slot-item", "badge-socket")):
                        self.assertEqual(r["native_max_diff"], 0, name)
                        self.assertTrue(r["ok"], name)
                icons = [r for r in result["assets"] if "icon_coverage_percent" in r]
                self.assertEqual(len(icons), 22)

    def test_scale_two_kit_with_new_pieces_passes(self):
        result = verify_kit.verify_kit(self.kit("neon", "--scale", "2"))
        self.assertEqual([(r["name"], r["failures"]) for r in result["assets"] if not r["ok"]], [])

    def overwrite(self, out, name, w, h, rgba):
        png_io.write_png(os.path.join(out, name + ".png"), w, h, rgba)

    def test_blank_icon_is_detected(self):
        out = self.kit()
        self.overwrite(out, "flat-modern-icon-coin", 64, 64, bytes(64 * 64 * 4))
        result = verify_kit.verify_kit(out)
        bad = {r["name"]: r["failures"] for r in result["assets"] if not r["ok"]}
        self.assertEqual(list(bad), ["flat-modern-icon-coin"])
        self.assertTrue(any("empty" in f for f in bad["flat-modern-icon-coin"]))

    def test_opaque_block_icon_is_detected(self):
        out = self.kit()
        self.overwrite(out, "flat-modern-icon-star", 64, 64, bytes((200, 10, 10, 255)) * (64 * 64))
        bad = {r["name"]: r["failures"] for r in verify_kit.verify_kit(out)["assets"] if not r["ok"]}
        self.assertEqual(list(bad), ["flat-modern-icon-star"])
        self.assertTrue(any("transparent" in f for f in bad["flat-modern-icon-star"]))

    def test_icon_with_no_alpha_variation_or_wrong_size_is_detected(self):
        out = self.kit()
        faint = bytes((255, 255, 255, 40)) * (64 * 64)           # alpha present but nothing opaque
        self.overwrite(out, "flat-modern-icon-heart", 64, 64, faint)
        self.overwrite(out, "flat-modern-icon-gear", 32, 32, bytes((255, 255, 255, 255)) * (32 * 32))
        bad = {r["name"]: r["failures"] for r in verify_kit.verify_kit(out)["assets"] if not r["ok"]}
        self.assertEqual(sorted(bad), ["flat-modern-icon-gear", "flat-modern-icon-heart"])
        self.assertTrue(any("manifest says" in f for f in bad["flat-modern-icon-gear"]))

    def test_broken_new_stretchable_piece_is_detected(self):
        out = self.kit()
        path = os.path.join(out, "flat-modern-slot-item.png")
        img = png_io.read_png(path)
        data = bytearray(img.rgba)
        y = 3
        for x in range(20, img.width - 20):
            if x % 2:
                data[(y * img.width + x) * 4:(y * img.width + x) * 4 + 4] = b"\xff\x00\xff\xff"
        png_io.write_png(path, img.width, img.height, bytes(data))
        bad = [r["name"] for r in verify_kit.verify_kit(out)["assets"] if not r["ok"]]
        self.assertEqual(bad, ["flat-modern-slot-item"])

    def test_cli_prints_icon_coverage_and_total(self):
        out = self.kit()
        code, stdout, err = fx.run_cli(verify_kit.main, [out, "--strict"])
        self.assertEqual(code, 0, stdout + err)
        self.assertIn("icon coverage", stdout)
        self.assertIn("58/58 assets passed", stdout)


class ContactSheetAndSources(unittest.TestCase):
    def test_contact_sheet_flows_all_icons_into_one_block(self):
        import contact_sheet
        with tempfile.TemporaryDirectory() as tmp:
            out, sheet = os.path.join(tmp, "kit"), os.path.join(tmp, "s.png")
            self.assertEqual(run_forge("--theme", "neon", "--kit", "--out", out)[0], 0)
            self.assertEqual(fx.run_cli(contact_sheet.main, [out, "--out", sheet])[0], 0)
            img = png_io.read_png(sheet)
            self.assertLess(img.height, 1900)      # 22 icons in one block, not 22 rows

    def test_new_modules_use_only_the_standard_library(self):
        stdlib = set(sys.stdlib_module_names)
        local = {"png_io", "slice_ui", "forge_raster", "forge_theme", "forge_icons", "forge_ui"}
        for name in ("forge_icons.py", "forge_raster.py", "forge_to_ui_kit.py"):
            with open(os.path.join(fx.SCRIPTS, name), "rb") as handle:
                tree = ast.parse(handle.read().decode("utf-8"))
            for node in ast.walk(tree):
                mods = []
                if isinstance(node, ast.Import):
                    mods = [a.name.split(".")[0] for a in node.names]
                elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                    mods = [node.module.split(".")[0]]
                for mod in mods:
                    self.assertTrue(mod in stdlib or mod in local, f"{name}: {mod}")

    def test_icon_code_draws_no_text_and_loads_no_fonts(self):
        with open(os.path.join(fx.SCRIPTS, "forge_icons.py"), "rb") as handle:
            text = handle.read().decode("utf-8").lower()
        for banned in ("truetype", ".ttf", ".otf", "imagefont", "urllib", "socket", "requests"):
            self.assertNotIn(banned, text)


# Pixel hashes (first 20 hex digits of sha256 of the RGBA bytes) of the 8 original components, in every state, for the
# three themes whose look must NOT change in 0.3. They were produced with the v0.2.0 code (git HEAD of this repo before
# the 0.3 work). Neon is left out on purpose: its palette changed in 0.3 (dark blue).
OLD_LOOK_HASHES = {
    "flat-modern/button/normal": "f8fa3199fd1090b62b6d",
    "flat-modern/button/hover": "e72e53996096a570984c",
    "flat-modern/button/pressed": "9ba6bfd924041dfa440c",
    "flat-modern/button/disabled": "07576dc430d58e07e1d4",
    "flat-modern/panel/normal": "e0aa21d71dea2e377f2d",
    "flat-modern/bar-track/normal": "d3dada26979911d85fbc",
    "flat-modern/bar-track/disabled": "c92ed8b4bbcc54f6fab1",
    "flat-modern/bar-fill/normal": "9f885d1aa2999521fe4f",
    "flat-modern/bar-fill/disabled": "7ec2903187574d3a6e9c",
    "flat-modern/toggle-track/normal": "a83b89a3963b3c150113",
    "flat-modern/toggle-track/hover": "ff27adb46f1517391b0e",
    "flat-modern/toggle-track/pressed": "e2224b440fcb833dc6f4",
    "flat-modern/toggle-track/disabled": "48575e0e27b1483c4d1e",
    "flat-modern/toggle-track/on": "8f25ceb741d31245b152",
    "flat-modern/toggle-knob/normal": "33d3a26823ed24abef98",
    "flat-modern/toggle-knob/disabled": "caea205ccef28be2d884",
    "flat-modern/slot/normal": "4b0641910deda2539536",
    "flat-modern/slot/hover": "051dc87ee9e6e4355476",
    "flat-modern/slot/pressed": "d356b0383492b78166a6",
    "flat-modern/slot/disabled": "89e117e7bb21f239a738",
    "flat-modern/input-field/normal": "ee063421c310135c1fea",
    "flat-modern/input-field/hover": "89ad2ad72c7a918833f0",
    "flat-modern/input-field/pressed": "5438fd6c375dede7036e",
    "flat-modern/input-field/disabled": "5587c924a88887c5b437",
    "cartoon-outline/button/normal": "a7ebb30cd99409b15786",
    "cartoon-outline/button/hover": "f709f8565671553d9ad0",
    "cartoon-outline/button/pressed": "15f2e0e6b2a9bdb00ea1",
    "cartoon-outline/button/disabled": "c2bdaf4ab0c4031bb2e1",
    "cartoon-outline/panel/normal": "0ed534ebfb867d2364a4",
    "cartoon-outline/bar-track/normal": "8ad09aa6df90745d9580",
    "cartoon-outline/bar-track/disabled": "b78b3988f39eed228036",
    "cartoon-outline/bar-fill/normal": "e1993a321b0cc907d9f8",
    "cartoon-outline/bar-fill/disabled": "d1e225cb1683ff6c86ef",
    "cartoon-outline/toggle-track/normal": "53fce220a7369666134c",
    "cartoon-outline/toggle-track/hover": "64115b64eadc36868c68",
    "cartoon-outline/toggle-track/pressed": "a2c97b5618bde3dd7b85",
    "cartoon-outline/toggle-track/disabled": "204970b915fe0d4292e2",
    "cartoon-outline/toggle-track/on": "cb850cc0f0de419543e4",
    "cartoon-outline/toggle-knob/normal": "ed8fdb37bd8cf57133ec",
    "cartoon-outline/toggle-knob/disabled": "6cf60555bfbb52334e0e",
    "cartoon-outline/slot/normal": "1507b50ade8473f03fe4",
    "cartoon-outline/slot/hover": "8fdd17300b98e3b54651",
    "cartoon-outline/slot/pressed": "299102efe8fefe16c0dc",
    "cartoon-outline/slot/disabled": "074ae88a9b5d12f8dfcb",
    "cartoon-outline/input-field/normal": "ab8a39ffa2be2d4c9a80",
    "cartoon-outline/input-field/hover": "c8aff0c3301e0165db02",
    "cartoon-outline/input-field/pressed": "e264a0ec7e49124fccc7",
    "cartoon-outline/input-field/disabled": "ee427427ffe4b634959a",
    "glass/button/normal": "f1436ed8d7dff941b99c",
    "glass/button/hover": "4de793a3103da5382f51",
    "glass/button/pressed": "610cca2ddbf9bee2814b",
    "glass/button/disabled": "a12114afea6c3788e920",
    "glass/panel/normal": "530e99018dac539312e5",
    "glass/bar-track/normal": "837ff762395ca3fcf149",
    "glass/bar-track/disabled": "ae46252b364f2ed0654d",
    "glass/bar-fill/normal": "dba10b1dae908c54ffaf",
    "glass/bar-fill/disabled": "b6a3b160020548049197",
    "glass/toggle-track/normal": "351d28b1a02b46af3dc7",
    "glass/toggle-track/hover": "83e79a3ea2cabc26a110",
    "glass/toggle-track/pressed": "aa55e1e7e707f45f3f32",
    "glass/toggle-track/disabled": "45cbec8ccdc779a2654a",
    "glass/toggle-track/on": "52501e81b3ce4d3079ea",
    "glass/toggle-knob/normal": "48b5ade221869b115f9d",
    "glass/toggle-knob/disabled": "f67dd71b51b073b531cd",
    "glass/slot/normal": "e0baeac166d9bd428c8f",
    "glass/slot/hover": "a0575aba7dec906c9ee8",
    "glass/slot/pressed": "5283cb21a5945405eb7e",
    "glass/slot/disabled": "8088bde1f7ba32b042ac",
    "glass/input-field/normal": "bf433ac8ea82f013dafe",
    "glass/input-field/hover": "b8ec28d16fcf26dfc437",
    "glass/input-field/pressed": "1b3491f3452c781f6ff0",
    "glass/input-field/disabled": "b4afc0073ea41cb4fead",
}


class OldComponentsKeepTheirLook(unittest.TestCase):
    def test_flat_cartoon_and_glass_pixels_are_identical_to_v02(self):
        seen = 0
        for key, want in OLD_LOOK_HASHES.items():
            theme, comp, state = key.split("/")
            got = hashlib.sha256(forge(theme, comp, state).rgba).hexdigest()[:20]
            with self.subTest(asset=key):
                self.assertEqual(got, want)
            seen += 1
        self.assertEqual(seen, 72)      # 3 themes x 24 component states


if __name__ == "__main__":
    unittest.main()
