"""Smoke tests that start the scripts as real subprocesses (--help, tiny/odd/medium images, stdlib-only imports)."""
import ast
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402

SCRIPTS = fx.SCRIPTS
SCRIPT_NAMES = ("png_io.py", "slice_ui.py", "compare.py", "store_sizes.py")
LOCAL_MODULES = {"png_io", "slice_ui", "compare", "store_sizes"}


def run(*args):
    return subprocess.run([sys.executable, *args], capture_output=True, text=True, encoding="utf-8", timeout=300)


class Smoke(unittest.TestCase):
    def test_help_for_every_cli_script(self):
        for name in ("slice_ui.py", "compare.py", "store_sizes.py"):
            with self.subTest(script=name):
                r = run(os.path.join(SCRIPTS, name), "--help")
                self.assertEqual(r.returncode, 0, r.stderr)
                self.assertIn("usage:", r.stdout)
                self.assertEqual(r.stderr, "")

    def test_only_standard_library_imports(self):
        stdlib = set(sys.stdlib_module_names)
        for name in SCRIPT_NAMES:
            with open(os.path.join(SCRIPTS, name), "rb") as handle:
                tree = ast.parse(handle.read().decode("utf-8"))
            for node in ast.walk(tree):
                mods = []
                if isinstance(node, ast.Import):
                    mods = [a.name.split(".")[0] for a in node.names]
                elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                    mods = [node.module.split(".")[0]]
                for mod in mods:
                    with self.subTest(script=name, module=mod):
                        self.assertTrue(mod in stdlib or mod in LOCAL_MODULES, mod)

    def test_full_pipeline_on_1x1_odd_and_300x200(self):
        cases = [("one", 1, 1, ["--left", "0"]),
                 ("odd", 7, 5, ["--left", "2", "--right", "2", "--top", "1", "--bottom", "1"]),
                 ("big", 300, 200, ["--left", "20", "--right", "20", "--top", "20", "--bottom", "20"])]
        with tempfile.TemporaryDirectory() as tmp:
            for name, w, h, ins in cases:
                with self.subTest(case=name):
                    src = fx.save(os.path.join(tmp, f"{name}.png"), w, h, fx.pattern_bytes(w * h * 4, seed=w))
                    out = os.path.join(tmp, f"{name}_out")
                    cmp_out = os.path.join(tmp, f"{name}_cmp")
                    steps = [(["slice_ui.py", src, "--out", out, *ins], (0,)),
                             (["compare.py", out, "--out", cmp_out, "--sizes", f"{w + 40}x{h + 40}"], (0,)),
                             (["store_sizes.py", out, "--recursive"], (0,))]
                    for argv, ok_codes in steps:
                        r = run(os.path.join(SCRIPTS, argv[0]), *argv[1:])
                        self.assertIn(r.returncode, ok_codes, f"{argv[0]}: {r.stderr}")
                        self.assertNotIn("Traceback", r.stderr)


if __name__ == "__main__":
    unittest.main()
