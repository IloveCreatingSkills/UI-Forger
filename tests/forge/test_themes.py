"""Tests for forge_theme.py: loading, validation messages, warnings for unknown keys, derived palette rules."""
import copy
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import forge_raster as fr  # noqa: E402
import forge_theme as ft  # noqa: E402

THEMES = os.path.join(fx.SCRIPTS, "themes")
SHIPPED = ("flat-modern", "neon", "cartoon-outline", "glass")

MINIMAL = {"name": "mini", "colours": {"surface": "#445566", "border": "#778899", "accent": "#00ccff"}}


def parse(data):
    return ft.parse_theme(copy.deepcopy(data), "test.json")


class Shipped(unittest.TestCase):
    def test_four_themes_ship_and_load_without_warnings(self):
        for name in SHIPPED:
            with self.subTest(theme=name):
                self.assertTrue(os.path.isfile(os.path.join(THEMES, name + ".json")))
                theme = ft.load_theme(os.path.join(THEMES, name + ".json"))
                self.assertEqual(theme.slug, name)
                self.assertEqual(theme.warnings, [])
                self.assertTrue(theme.description)

    def test_shipped_theme_name_resolves_without_path(self):
        self.assertEqual(ft.load_theme("neon").slug, "neon")
        self.assertEqual(ft.load_theme("neon.json").slug, "neon")

    def test_every_colour_in_shipped_themes_is_a_hex_string(self):
        for name in SHIPPED:
            with open(os.path.join(THEMES, name + ".json"), "rb") as handle:
                data = json.loads(handle.read().decode("utf-8"))
            for key, value in data["colours"].items():
                with self.subTest(theme=name, key=key):
                    self.assertRegex(value, r"^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$")

    def test_template_loads_cleanly_and_comments_are_ignored(self):
        theme = ft.load_theme(os.path.join(THEMES, "_template.json"))
        self.assertEqual(theme.warnings, [])
        self.assertEqual(theme.slug, "my-theme")

    def test_shipped_themes_differ_visibly(self):
        surfaces = {ft.load_theme(n).surface for n in SHIPPED}
        self.assertEqual(len(surfaces), 4)


class Errors(unittest.TestCase):
    def err(self, data):
        with self.assertRaises(ft.ThemeError) as ctx:
            parse(data)
        return str(ctx.exception)

    def test_missing_name(self):
        data = copy.deepcopy(MINIMAL)
        del data["name"]
        self.assertIn("name: required", self.err(data))

    def test_bad_hex_names_the_key(self):
        data = copy.deepcopy(MINIMAL)
        data["colours"]["surface"] = "red"
        msg = self.err(data)
        self.assertIn("colours.surface", msg)
        self.assertIn("hex colour", msg)
        self.assertIn("test.json", msg)

    def test_missing_required_colour(self):
        data = copy.deepcopy(MINIMAL)
        del data["colours"]["accent"]
        self.assertIn("colours.accent: required but missing", self.err(data))

    def test_missing_colours_block(self):
        self.assertIn("colours: required", self.err({"name": "x"}))

    def test_wrong_type_and_range(self):
        data = copy.deepcopy(MINIMAL)
        data["radius"] = "8"
        data["border_width"] = 99
        msg = self.err(data)
        self.assertIn("radius: expected a number", msg)
        self.assertIn("border_width: 99 is outside the allowed range 0..16", msg)

    def test_bool_is_not_a_number(self):
        data = copy.deepcopy(MINIMAL)
        data["radius"] = True
        self.assertIn("radius: expected a number", self.err(data))

    def test_all_problems_are_reported_together(self):
        data = {"name": "", "colours": {"surface": "x", "border": "y"}, "shadow": {"alpha": 5}}
        msg = self.err(data)
        self.assertGreaterEqual(msg.count("\n  - "), 4)
        self.assertIn("shadow.alpha", msg)

    def test_gradient_needs_both_colours_and_vertical_direction(self):
        data = copy.deepcopy(MINIMAL)
        data["gradient"] = {"top": "#ffffff", "direction": "horizontal"}
        msg = self.err(data)
        self.assertIn("gradient.bottom: required", msg)
        self.assertIn("gradient.direction", msg)

    def test_outline_needs_colour(self):
        data = copy.deepcopy(MINIMAL)
        data["outline"] = {"width": 2}
        self.assertIn("outline.colour: required", self.err(data))

    def test_unsupported_schema_version(self):
        data = copy.deepcopy(MINIMAL)
        data["schema_version"] = 2
        self.assertIn("schema_version", self.err(data))

    def test_not_an_object(self):
        with self.assertRaises(ft.ThemeError):
            ft.parse_theme([1, 2], "x.json")

    def test_invalid_json_and_missing_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "broken.json")
            with open(path, "wb") as handle:
                handle.write(b'{"name": ')
            with self.assertRaises(ft.ThemeError) as ctx:
                ft.load_theme(path)
            self.assertIn("not valid JSON", str(ctx.exception))
            with self.assertRaises(ft.ThemeError) as ctx:
                ft.load_theme(os.path.join(tmp, "nope"))
            self.assertIn("shipped themes", str(ctx.exception))
            self.assertIn("neon", str(ctx.exception))


class Warnings(unittest.TestCase):
    def test_unknown_key_warns_with_suggestion(self):
        data = copy.deepcopy(MINIMAL)
        data["colors"] = {}
        theme = parse(data)
        self.assertTrue(any("unknown key 'colors'" in w and "colours" in w for w in theme.warnings))

    def test_unknown_nested_key_warns_with_path(self):
        data = copy.deepcopy(MINIMAL)
        data["shadow"] = {"dy": 2, "blurr": 3}
        theme = parse(data)
        self.assertTrue(any("shadow.blurr" in w for w in theme.warnings))

    def test_underscore_keys_are_comments_everywhere(self):
        data = copy.deepcopy(MINIMAL)
        data["_note"] = "hello"
        data["colours"]["_why"] = "because"
        data["shadow"] = {"_x": 1, "dy": 1}
        self.assertEqual(parse(data).warnings, [])

    def test_long_name_is_cut_with_warning(self):
        data = copy.deepcopy(MINIMAL)
        data["name"] = "an extremely long theme name that cannot fit"
        theme = parse(data)
        self.assertLessEqual(len(theme.slug), ft.MAX_THEME_SLUG)
        self.assertFalse(theme.slug.endswith("-"))
        self.assertTrue(any("longer than" in w for w in theme.warnings))

    def test_name_is_slugified(self):
        data = copy.deepcopy(MINIMAL)
        data["name"] = "Çağrı Neon!"
        self.assertEqual(parse(data).slug, "cagri-neon")


class Rules(unittest.TestCase):
    def test_defaults_and_null_sections(self):
        data = copy.deepcopy(MINIMAL)
        data.update({"shadow": None, "outline": None, "glow": None, "highlight": None, "gradient": None})
        theme = parse(data)
        self.assertEqual((theme.radius, theme.border_width, theme.pill), (8.0, 1.0, True))
        self.assertIsNone(theme.shadow)
        self.assertIsNone(theme.gradient)

    def test_short_and_alpha_hex(self):
        self.assertEqual(fr.parse_hex("#fff"), (255.0, 255.0, 255.0, 1.0))
        c = fr.parse_hex("#ff000080")
        self.assertEqual(c[:3], (255.0, 0.0, 0.0))
        self.assertAlmostEqual(c[3], 128 / 255)
        self.assertEqual(fr.to_hex(c), "#ff000080")
        self.assertEqual(fr.to_hex(fr.parse_hex("#1a2b3c")), "#1a2b3c")

    def test_derived_palette_rules(self):
        theme = parse(MINIMAL)
        surface = theme.surface
        self.assertEqual(theme.panel, fr.darken(surface, 0.30))
        self.assertEqual(theme.well, fr.darken(theme.panel, 0.35))
        self.assertIsNone(theme.hover_delta)
        self.assertIsNone(theme.pressed_delta)

    def test_explicit_colours_win_and_give_deltas(self):
        data = copy.deepcopy(MINIMAL)
        data["colours"].update({"surface_hover": "#556677", "panel": "#101010", "field": "#000000"})
        theme = parse(data)
        self.assertEqual(theme.panel, fr.parse_hex("#101010"))
        self.assertEqual(theme.well, fr.parse_hex("#000000"))
        self.assertEqual(theme.hover_delta[:3], (0x55 - 0x44, 0x66 - 0x55, 0x77 - 0x66))

    def test_theme_loaded_from_file_with_bom(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "bom.json")
            with open(path, "wb") as handle:
                handle.write(b"\xef\xbb\xbf" + json.dumps(MINIMAL).encode("utf-8"))
            self.assertEqual(ft.load_theme(path).slug, "mini")


if __name__ == "__main__":
    unittest.main()
