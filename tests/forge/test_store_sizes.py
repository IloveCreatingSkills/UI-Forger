import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_fixtures as fx  # noqa: E402
import store_sizes  # noqa: E402


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = self._tmp.name
        self.addCleanup(self._tmp.cleanup)

    def png(self, name, w, h, folder=None):
        folder = folder or self.tmp
        os.makedirs(folder, exist_ok=True)
        return fx.save(os.path.join(folder, name), w, h, fx.pattern_bytes(w * h * 4))

    def run_json(self, *argv):
        code, out, err = fx.run_cli(store_sizes.main, [*argv, "--json"])
        return code, (json.loads(out) if out.strip() else None), err


class Sizes(Base):
    def test_power_of_two(self):
        for n, expected in ((1, True), (2, True), (3, False), (64, True), (96, False), (1024, True), (0, False)):
            with self.subTest(n=n):
                self.assertEqual(store_sizes.is_power_of_two(n), expected)

    def test_numbers_match_the_file(self):
        p = self.png("a.png", 96, 64)
        code, data, _e = self.run_json(p)
        self.assertEqual(code, 0)
        f = data["files"][0]
        self.assertEqual((f["width"], f["height"]), (96, 64))
        self.assertEqual(f["rgba_bytes"], 96 * 64 * 4)
        self.assertEqual(f["file_bytes"], os.path.getsize(p))
        self.assertFalse(f["power_of_two"])
        self.assertEqual(f["mip_estimate_bytes"], 96 * 64 * 4 * 4 // 3)
        self.assertEqual(data["totals"], {"files": 1, "file_bytes": os.path.getsize(p), "rgba_bytes": 96 * 64 * 4})

    def test_power_of_two_flag_true(self):
        code, data, _e = self.run_json(self.png("p.png", 64, 32))
        self.assertTrue(data["files"][0]["power_of_two"])
        self.assertEqual(data["files"][0]["warnings"], [])

    def test_multiple_of_four_warning(self):
        _c, data, _e = self.run_json(self.png("o.png", 7, 5), self.png("e.png", 8, 8))
        by = {f["path"].rsplit("/", 1)[-1]: [w["code"] for w in f["warnings"]] for f in data["files"]}
        self.assertEqual(by["o.png"], ["not_multiple"])
        self.assertEqual(by["e.png"], [])

    def test_multiple_of_zero_disables(self):
        _c, data, _e = self.run_json(self.png("o.png", 7, 5), "--multiple-of", "0")
        self.assertEqual(data["files"][0]["warnings"], [])

    def test_dimension_budget_warning(self):
        p = self.png("big.png", 40, 8)
        _c, data, _e = self.run_json(p, "--max-dim", "32")
        self.assertIn("over_max_dim", [w["code"] for w in data["files"][0]["warnings"]])
        _c, data, _e = self.run_json(p, "--max-dim", "40")
        self.assertNotIn("over_max_dim", [w["code"] for w in data["files"][0]["warnings"]])

    def test_file_size_and_memory_budgets(self):
        p = self.png("m.png", 32, 32)
        _c, data, _e = self.run_json(p, "--max-bytes", "100", "--max-mem-mib", "0.001")
        codes = [w["code"] for w in data["files"][0]["warnings"]]
        self.assertIn("over_max_bytes", codes)
        self.assertIn("over_max_memory", codes)

    def test_npot_warning_is_opt_in(self):
        p = self.png("n.png", 12, 12)
        _c, data, _e = self.run_json(p)
        self.assertNotIn("not_power_of_two", [w["code"] for w in data["files"][0]["warnings"]])
        _c, data, _e = self.run_json(p, "--warn-npot")
        self.assertIn("not_power_of_two", [w["code"] for w in data["files"][0]["warnings"]])

    def test_hard_limit_from_header_only_png(self):
        p = os.path.join(self.tmp, "huge.png")
        with open(p, "wb") as handle:
            handle.write(fx.header_only_png(8000, 16))
        code, data, _e = self.run_json(p, "--strict")
        self.assertEqual(code, 2)
        levels = {w["code"]: w["level"] for w in data["files"][0]["warnings"]}
        self.assertEqual(levels["over_open_cloud_dimension_limit"], "error")

    def test_unsupported_png_is_reported_with_a_note(self):
        p = os.path.join(self.tmp, "i.png")
        with open(p, "wb") as handle:
            handle.write(fx.header_only_png(16, 16, interlace=1))
        code, data, _e = self.run_json(p, "--strict")
        self.assertEqual(code, 0)  # notes do not count as warnings
        self.assertEqual(data["files"][0]["interlaced"], True)
        self.assertEqual(data["files"][0]["warnings"][0]["level"], "note")

    def test_limits_block_marks_unverified_defaults(self):
        _c, data, _e = self.run_json(self.png("a.png", 4, 4))
        self.assertEqual(data["limits"]["unverified_defaults"], ["max_dim", "max_bytes", "multiple_of"])
        self.assertEqual((data["limits"]["max_dim"], data["limits"]["max_bytes"]), (1024, 8 * 1024 * 1024))
        self.assertIn("create.roblox.com", data["limits"]["verified_from"])


class Inputs(Base):
    def test_non_png_exits_one_but_others_are_reported(self):
        good = self.png("good.png", 8, 8)
        bad = os.path.join(self.tmp, "bad.png")
        with open(bad, "wb") as handle:
            handle.write(b"\xff\xd8\xff\xe0" + bytes(30))
        code, data, err = self.run_json(bad, good)
        self.assertEqual(code, 1)
        self.assertEqual([f["path"].rsplit("/", 1)[-1] for f in data["files"]], ["good.png"])
        self.assertEqual(len(data["errors"]), 1)
        self.assertIn("convert JPEG/WebP to PNG first", err)

    def test_zero_byte_file_is_an_error(self):
        z = os.path.join(self.tmp, "zero.png")
        open(z, "wb").close()
        code, _d, err = self.run_json(z)
        self.assertEqual(code, 1)
        self.assertIn("empty", err)

    def test_empty_folder_exits_one(self):
        empty = os.path.join(self.tmp, "empty")
        os.makedirs(empty)
        code, _d, err = fx.run_cli(store_sizes.main, [empty])[0:1] + (None, "")
        self.assertEqual(code, 1)

    def test_empty_folder_message(self):
        empty = os.path.join(self.tmp, "empty")
        os.makedirs(empty)
        _c, _o, err = fx.run_cli(store_sizes.main, [empty])
        self.assertIn("no PNG files found", err)

    def test_missing_path(self):
        code, _o, err = fx.run_cli(store_sizes.main, [os.path.join(self.tmp, "nope.png")])
        self.assertEqual(code, 1)
        self.assertIn("not found", err)

    def test_folder_scan_and_recursive(self):
        self.png("a.png", 4, 4)
        self.png("b.PNG", 4, 4)
        self.png("c.png", 4, 4, os.path.join(self.tmp, "sub"))
        with open(os.path.join(self.tmp, "notes.txt"), "w") as handle:
            handle.write("x")
        _c, flat, _e = self.run_json(self.tmp)
        _c, deep, _e = self.run_json(self.tmp, "--recursive")
        self.assertEqual(len(flat["files"]), 2)
        self.assertEqual(len(deep["files"]), 3)
        self.assertEqual(deep["totals"]["files"], 3)

    def test_strict_exit_codes(self):
        p = self.png("w.png", 40, 8)
        self.assertEqual(fx.run_cli(store_sizes.main, [p, "--max-dim", "16"])[0], 0)
        self.assertEqual(fx.run_cli(store_sizes.main, [p, "--max-dim", "16", "--strict"])[0], 2)
        self.assertEqual(fx.run_cli(store_sizes.main, [p, "--strict", "--max-dim", "0", "--multiple-of", "0"])[0], 0)

    def test_table_output_lists_file_and_totals(self):
        p = self.png("table.png", 16, 16)
        code, out, _e = fx.run_cli(store_sizes.main, [p])
        self.assertEqual(code, 0)
        self.assertIn("table.png", out)
        self.assertIn("16x16", out)
        self.assertIn("total: 1 file(s)", out)
        self.assertIn("unverified defaults", out)

    def test_negative_budget_rejected(self):
        self.assertEqual(fx.run_cli(store_sizes.main, [self.png("a.png", 4, 4), "--max-dim", "-1"])[0], 1)


if __name__ == "__main__":
    unittest.main()
