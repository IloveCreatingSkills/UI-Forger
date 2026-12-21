"""Static checks for Route C (the Luau UI kit).

These tests read text only. They do NOT run Luau: the kit itself was checked by
looking at Studio screenshots and reading tween values in a playtest (see
skills/ui-forger/references/luau.md). Standard library only.

    python -I -B -m unittest discover -s tests/luau
"""
import json
import os
import re
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SKILL = os.path.join(ROOT, "skills", "ui-forger")
CODEX = os.path.join(ROOT, ".agents", "skills", "ui-forger")
MODULE = os.path.join(SKILL, "luau", "UIForgerKit.luau")
DOC = os.path.join(SKILL, "references", "luau.md")

THEMES = ["neon", "cartoon-outline", "glass", "flat-modern"]
SCREENS = ["shop", "inventory", "settings", "hud", "confirm", "rewards", "quests", "pause"]
COMPONENTS = ["Window", "Button", "IconButton", "SlotGrid", "TabBar", "ProgressBar", "Toggle",
              "Slider", "StatRow", "Divider", "Badge", "ConfirmDialog"]


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read().replace("\r\n", "\n")


def code_only(text):
    """Luau source without comments and quoted strings (rough, good enough for counts)."""
    text = re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)
    text = re.sub(r"--[^\n]*", "", text)
    text = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', text)
    return text


class ModuleFile(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = read(MODULE)
        cls.code = code_only(cls.src)

    def test_exists_and_strict(self):
        self.assertTrue(os.path.isfile(MODULE))
        self.assertTrue(self.src.startswith("--!strict"), "first line must be --!strict")

    def test_no_deprecated_scheduler_calls(self):
        for name in ("wait", "spawn", "delay"):
            self.assertIsNone(re.search(r"(?<![\w.:])%s\s*\(" % name, self.code), name + "( found")

    def test_no_deprecated_patterns(self):
        bad = {
            "Instance.new with a parent argument": r"Instance\.new\(\s*[^()]+,\s*[^()]+\)",
            "game.Workspace": r"game\.Workspace",
            "FindPartOnRay": r"FindPartOnRay",
            "Draggable": r"\.Draggable\b",
            "table.getn": r"table\.getn",
            "tick()": r"(?<![\w.])tick\s*\(",
            "LoadAnimation": r"LoadAnimation",
            "MouseButton1Click": r"MouseButton1Click\b",
        }
        for label, pattern in bad.items():
            self.assertIsNone(re.search(pattern, self.code), label)

    def test_no_images_or_network(self):
        for word in ("rbxassetid", "ImageLabel", "ImageButton", "HttpService", "MarketplaceService",
                     "InsertService", "DataStoreService", "http://", "https://"):
            self.assertNotIn(word, self.code, word)

    def test_brackets_balance(self):
        for a, b in ("()", "{}", "[]"):
            self.assertEqual(self.code.count(a), self.code.count(b), a + b)

    def test_returns_the_module_table(self):
        self.assertTrue(self.src.rstrip().endswith("return Kit"))

    def test_public_api(self):
        for name in ("function Kit.mount", "function Kit.demo", "function Kit.new", "function Kit.fitScale"):
            self.assertIn(name, self.src)
        for comp in COMPONENTS + ["Icon", "Slot"]:
            self.assertIn("function UI.%s(" % comp, self.src, comp)

    def test_every_theme_and_screen_present(self):
        for t in THEMES:
            self.assertIn('["%s"] = {' % t, self.src, t)
        for s in SCREENS:
            self.assertIn("SCREENS.%s = function" % s, self.src, s)

    def test_theme_accents_match_forge_json(self):
        for t in THEMES:
            path = os.path.join(SKILL, "scripts", "forge", "themes", t + ".json")
            accent = json.loads(read(path))["colours"]["accent"][:7].lower()
            self.assertIn(accent, self.src.lower(), "%s accent %s" % (t, accent))

    def test_touch_target_constant(self):
        self.assertRegex(self.src, r"MIN_TOUCH\s*=\s*44")

    def test_cleanup_is_present(self):
        self.assertIn("function UI.Destroy", self.src)
        self.assertIn("Disconnect()", self.src)


class DocsMatchModule(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = read(MODULE)
        cls.doc = read(DOC)

    def test_doc_names_all_themes_and_screens_and_they_exist(self):
        for name in THEMES + SCREENS:
            self.assertIn("`%s`" % name, self.doc, name)
            self.assertIn(name, self.src, name)

    def test_doc_components_exist_in_module(self):
        for comp in re.findall(r"`([A-Z][A-Za-z]+)`", self.doc.split("## Parts", 1)[1].split("Buttons and slots", 1)[0]):
            if comp in ("ItemData",):
                continue
            self.assertIn("UI.%s(" % comp, self.src, comp)

    def test_icons_named_in_doc_exist(self):
        block = self.src.split("Kit.iconNames = {", 1)[1].split("}", 1)[0]
        names = re.findall(r'"([a-z-]+)"', block)
        self.assertEqual(len(names), 55)
        self.assertEqual(len(set(names)), 55)
        for n in names:
            self.assertIn(n, self.doc, n)
            self.assertRegex(self.src, r'(?m)^\t(\["%s"\]|%s) = function' % (n, n), n)

    def test_doc_has_limits_and_capture_sections(self):
        self.assertIn("## Limits", self.doc)
        self.assertIn("## Verify with screenshots", self.doc)
        self.assertIn("screen_capture", self.doc)

    def test_hero_images_exist(self):
        img = os.path.join(ROOT, "docs", "img")
        shots = [f for f in os.listdir(img) if f.startswith("luau_")]
        self.assertGreaterEqual(len(shots), 4)


class SkillFiles(unittest.TestCase):
    def test_both_skill_files_mention_route_c_first(self):
        for base in (SKILL, CODEX):
            text = read(os.path.join(base, "SKILL.md"))
            self.assertIn("Route C", text)
            self.assertIn("luau/UIForgerKit.luau", text)
            self.assertIn("Version: 0.5.0", text)
            self.assertLess(text.index("## C. Route C"), text.index("## 0. Ask once"))
            self.assertLessEqual(len(text.split("\n")), 150, base)

    def test_rules_identical(self):
        def rules(path):
            t = read(path)
            return t.split("## 7. Rules", 1)[1].split("\n## ", 1)[0].strip()
        self.assertEqual(rules(os.path.join(SKILL, "SKILL.md")), rules(os.path.join(CODEX, "SKILL.md")))

    def test_plugin_version(self):
        plugin = json.loads(read(os.path.join(ROOT, ".claude-plugin", "plugin.json")))
        self.assertEqual(plugin["version"], "0.5.0")

    def test_codex_copy_of_module_is_identical(self):
        self.assertEqual(read(MODULE), read(os.path.join(CODEX, "luau", "UIForgerKit.luau")))
        self.assertTrue(os.path.isfile(os.path.join(CODEX, "luau", "examples", "inventory.client.luau")))

    def test_model_file_holds_the_module(self):
        import xml.etree.ElementTree as ET
        for base in (os.path.join(ROOT, "skills", "ui-forger"), CODEX):
            root = ET.parse(os.path.join(base, "luau", "UIForgerKit.rbxmx")).getroot()
            props = {p.get("name"): p.text for p in root.find("Item").find("Properties")}
            self.assertEqual(props["Name"], "UIForgerKit")
            self.assertEqual(props["Source"], read(os.path.join(base, "luau", "UIForgerKit.luau")))

    def test_readme_mentions_route_c(self):
        readme = read(os.path.join(ROOT, "README.md"))
        self.assertIn("Route C", readme)
        self.assertIn("Studio screenshots", readme)

    def test_sync_check_reports_zero_problems(self):
        proc = subprocess.run([sys.executable, "-B", os.path.join(ROOT, "scripts", "sync_skills.py"), "--check"],
                              capture_output=True, text=True, cwd=ROOT)
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("Problems: 0", proc.stdout)


if __name__ == "__main__":
    unittest.main()
