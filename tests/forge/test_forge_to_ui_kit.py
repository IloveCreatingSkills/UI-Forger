"""Tests for forge_to_ui_kit.py: the bridge from kit_manifest.json to the ui_kit.json schema of the image route."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import forge_to_ui_kit as bridge  # noqa: E402
import forge_ui  # noqa: E402

REPO = os.path.normpath(os.path.join(fx.HERE, "..", ".."))
OLD_ROUTE_KIT = os.path.join(REPO, "examples", "simple-panel", "ui_out", "ui_kit.json")


def read_json(path):
    with open(path, "rb") as handle:
        return json.loads(handle.read().decode("utf-8"))


class Bridge(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="bridge_")
        cls.kit1 = os.path.join(cls.tmp, "k1")
        cls.kit2 = os.path.join(cls.tmp, "k2")
        comps = "button,bar-track,toggle-knob,panel"
        code, _out, err = fx.run_cli(forge_ui.main, ["--theme", "neon", "--component", comps, "--out", cls.kit1])
        assert code == 0, err
        code, _out, err = fx.run_cli(forge_ui.main, ["--theme", "flat-modern", "--component", "button,toggle-knob",
                                                      "--scale", "2", "--out", cls.kit2])
        assert code == 0, err

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def setUp(self):
        for kit in (self.kit1, self.kit2):
            path = os.path.join(kit, "ui_kit.json")
            if os.path.exists(path):
                os.remove(path)

    def convert(self, kit, *extra):
        code, out, err = fx.run_cli(bridge.main, [kit, *extra])
        return code, out, err

    def test_writes_ui_kit_with_one_piece_per_asset(self):
        code, out, err = self.convert(self.kit1)
        self.assertEqual(code, 0, err)
        kit = read_json(os.path.join(self.kit1, "ui_kit.json"))
        manifest = read_json(os.path.join(self.kit1, "kit_manifest.json"))
        self.assertEqual([p["name"] for p in kit["pieces"]], [a["name"] for a in manifest["assets"]])
        self.assertEqual(kit["source"], "kit_manifest.json")
        self.assertEqual(kit["scale"], 1.0)
        self.assertEqual(kit["theme"], "neon")
        for piece in kit["pieces"]:
            self.assertTrue(os.path.isfile(os.path.join(self.kit1, piece["file"])))

    def test_margins_and_roblox_rect_match_the_manifest_independently(self):
        self.convert(self.kit1)
        kit = {p["name"]: p for p in read_json(os.path.join(self.kit1, "ui_kit.json"))["pieces"]}
        manifest = read_json(os.path.join(self.kit1, "kit_manifest.json"))
        checked = 0
        for a in manifest["assets"]:
            if a["stretch"] == "none":
                continue
            p, i = kit[a["name"]], a["insets"]
            self.assertEqual(p["nine_slice_LTRB"], [i["left"], i["top"], i["right"], i["bottom"]])
            mx, my = a["roblox"]["SliceCenter"]["max"]["x"], a["roblox"]["SliceCenter"]["max"]["y"]
            self.assertEqual(p["engines"]["roblox_SliceCenter"],
                             f"Rect.new({i['left']}, {i['top']}, {mx}, {my})")
            self.assertEqual(p["size"], [a["width"], a["height"]])
            checked += 1
        self.assertEqual(checked, 7)   # button x4 states, panel, bar-track x2 (the knob does not stretch)

    def test_engine_values_follow_the_image_route_formulas(self):
        e = bridge.engine_values(63, 49, 30, 24, 29, 21, 1)
        self.assertEqual(e["unity_border_LBRT"], [30, 21, 29, 24])
        self.assertEqual(e["godot_patch_margin_LTRB"], [30, 24, 29, 21])
        self.assertEqual(e["gamemaker_nine_slice_LTRB"], [30, 24, 29, 21])
        self.assertEqual(e["unreal_margin_LTRB"], [0.4762, 0.4898, 0.4603, 0.4286])
        self.assertEqual(e["roblox_SliceCenter"], "Rect.new(30, 24, 34, 28)")
        self.assertEqual(e["css_border_image"], "border-image: url(FILE) 24 29 21 30 fill / 24px 29px 21px 30px stretch;")
        self.assertNotIn("roblox_SliceScale", e)

    def test_same_schema_as_the_image_route(self):
        self.assertTrue(os.path.isfile(OLD_ROUTE_KIT), "examples/simple-panel/ui_out/ui_kit.json is the reference schema")
        old = read_json(OLD_ROUTE_KIT)
        self.convert(self.kit1)
        new = read_json(os.path.join(self.kit1, "ui_kit.json"))
        self.assertTrue(set(old) <= set(new), "top-level keys of the image route must all be present")
        old_slice = next(p for p in old["pieces"] if "nine_slice_LTRB" in p)
        old_plain = next(p for p in old["pieces"] if "nine_slice_LTRB" not in p)
        new_slice = next(p for p in new["pieces"] if "nine_slice_LTRB" in p)
        new_plain = next(p for p in new["pieces"] if "nine_slice_LTRB" not in p)
        self.assertTrue(set(old_slice) <= set(new_slice))
        self.assertTrue(set(old_slice["engines"]) <= set(new_slice["engines"]))
        self.assertTrue(set(old_plain) <= set(new_plain))
        self.assertEqual(type(old["scale"]), type(new["scale"]))
        self.assertEqual(len(old_slice["nine_slice_LTRB"]), len(new_slice["nine_slice_LTRB"]))

    def test_fixed_size_piece_has_no_nine_slice(self):
        self.convert(self.kit1)
        kit = {p["name"]: p for p in read_json(os.path.join(self.kit1, "ui_kit.json"))["pieces"]}
        knob = kit["neon-toggle-knob"]
        self.assertNotIn("nine_slice_LTRB", knob)
        self.assertNotIn("engines", knob)
        self.assertEqual(knob["stretch"], "none")
        self.assertEqual(kit["neon-bar-track"]["stretch"], "horizontal")
        self.assertIn("nine_slice_LTRB", kit["neon-bar-track"])

    def test_states_are_kept(self):
        self.convert(self.kit1)
        kit = {p["name"]: p for p in read_json(os.path.join(self.kit1, "ui_kit.json"))["pieces"]}
        self.assertEqual(kit["neon-button--hover"]["state"], "hover")
        self.assertEqual(kit["neon-button--pressed"]["component"], "button")
        self.assertEqual(kit["neon-button"]["state"], "normal")

    def test_2x_kit_records_pixel_ratio_and_slice_scale(self):
        self.convert(self.kit2)
        kit = read_json(os.path.join(self.kit2, "ui_kit.json"))
        self.assertEqual(kit["pixel_ratio"], 2)
        button = next(p for p in kit["pieces"] if p["name"] == "flat-modern-button")
        self.assertEqual(button["size"], [192, 80])
        self.assertEqual(button["engines"]["roblox_SliceScale"], 0.5)

    def test_refuses_to_overwrite_without_force(self):
        self.assertEqual(self.convert(self.kit1)[0], 0)
        path = os.path.join(self.kit1, "ui_kit.json")
        with open(path, "wb") as handle:
            handle.write(b"keep me")
        code, _out, err = self.convert(self.kit1)
        self.assertEqual(code, 1)
        self.assertIn("--force", err)
        with open(path, "rb") as handle:
            self.assertEqual(handle.read(), b"keep me")
        self.assertEqual(self.convert(self.kit1, "--force")[0], 0)
        self.assertNotEqual(read_json(path)["pieces"], [])

    def test_output_is_deterministic(self):
        self.convert(self.kit1)
        path = os.path.join(self.kit1, "ui_kit.json")
        with open(path, "rb") as handle:
            first = handle.read()
        self.convert(self.kit1, "--force")
        with open(path, "rb") as handle:
            self.assertEqual(handle.read(), first)

    def test_dry_run_prints_and_writes_nothing(self):
        code, out, _err = self.convert(self.kit1, "--dry-run")
        self.assertEqual(code, 0)
        self.assertFalse(os.path.exists(os.path.join(self.kit1, "ui_kit.json")))
        self.assertEqual(json.loads(out)["theme"], "neon")

    def test_custom_out_path(self):
        target = os.path.join(self.tmp, "elsewhere", "kit.json")
        code, _out, err = self.convert(self.kit1, "--out", target)
        self.assertEqual(code, 0, err)
        self.assertTrue(os.path.isfile(target))
        os.remove(target)

    def test_missing_manifest_is_an_input_error(self):
        empty = os.path.join(self.tmp, "empty")
        os.makedirs(empty, exist_ok=True)
        code, _out, err = self.convert(empty)
        self.assertEqual(code, 1)
        self.assertIn("kit_manifest.json", err)

    def test_size_mismatch_and_missing_png_are_input_errors(self):
        bad = os.path.join(self.tmp, "bad")
        shutil.copytree(self.kit1, bad)
        manifest_path = os.path.join(bad, "kit_manifest.json")
        data = read_json(manifest_path)
        data["assets"][0]["width"] += 1
        with open(manifest_path, "wb") as handle:
            handle.write(json.dumps(data).encode("utf-8"))
        code, _out, err = self.convert(bad)
        self.assertEqual(code, 1)
        self.assertIn("manifest says", err)
        self.assertFalse(os.path.exists(os.path.join(bad, "ui_kit.json")))
        data["assets"][0]["width"] -= 1
        with open(manifest_path, "wb") as handle:
            handle.write(json.dumps(data).encode("utf-8"))
        os.remove(os.path.join(bad, data["assets"][0]["file"]))
        code, _out, err = self.convert(bad)
        self.assertEqual(code, 1)
        self.assertIn("missing", err)
        shutil.rmtree(bad, ignore_errors=True)

    def test_unknown_schema_version_is_refused(self):
        bad = os.path.join(self.tmp, "schema")
        os.makedirs(bad, exist_ok=True)
        with open(os.path.join(bad, "kit_manifest.json"), "wb") as handle:
            handle.write(json.dumps({"schema_version": 99, "assets": []}).encode("utf-8"))
        code, _out, err = self.convert(bad)
        self.assertEqual(code, 1)
        self.assertIn("schema_version", err)

    def test_subprocess_help(self):
        script = os.path.join(fx.SCRIPTS, "forge_to_ui_kit.py")
        r = subprocess.run([sys.executable, script, "--help"], capture_output=True, text=True, encoding="utf-8",
                           timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("usage:", r.stdout)


if __name__ == "__main__":
    unittest.main()
