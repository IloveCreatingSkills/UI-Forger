#!/usr/bin/env python3
"""Smoke test for the UI Forger scripts. Needs only Python 3 and Pillow.

    python tests/smoke_test.py

Draws the example images in a temporary folder, runs every script on them
and checks the results: number of pieces, 9-slice margins, transparency,
the stretch preview, the compare score and the store sizes. It also checks
an already-transparent sheet, a noisy sheet and a 2x sheet. It does not
test any engine: Roblox, Unity, Godot, Unreal and the web are wired by hand.
"""
import json
import os
import random
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPTS = os.path.join(ROOT, "skills", "ui-forger", "scripts")
EXAMPLE = os.path.join(ROOT, "examples", "simple-panel")
failures = []


def run(*args, cwd=None):
    r = subprocess.run([sys.executable, *args], cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(f"FAILED: {' '.join(args)}\n{r.stdout}\n{r.stderr}")
    return r.stdout


def check(ok, what):
    print(("  ok   " if ok else "  FAIL ") + what)
    if not ok:
        failures.append(what)


def slice_flow(work, sheet, extra=()):
    out = os.path.join(work, "ui_out_" + os.path.splitext(os.path.basename(sheet))[0])
    run(os.path.join(SCRIPTS, "slice_ui.py"), "detect", sheet, "--out", out)
    with open(os.path.join(out, "_detected.json")) as f:
        spec = json.load(f)
    names = ["panel_main", "btn_buy", "btn_buy_pressed", "icon_coin"]
    for p, n in zip(spec["pieces"], names):
        p["name"], p["slice"] = n, n != "icon_coin"
    spec_path = os.path.join(out, "spec.json")
    with open(spec_path, "w") as f:
        json.dump(spec, f)
    run(os.path.join(SCRIPTS, "slice_ui.py"), "export", sheet, "--spec", spec_path, "--out", out,
        "--compact", *extra)
    with open(os.path.join(out, "ui_kit.json")) as f:
        kit = {p["name"]: p for p in json.load(f)["pieces"]}
    return out, len(spec["pieces"]), kit


def main():
    work = tempfile.mkdtemp(prefix="ui_forger_test_")
    print(f"Working in {work}")
    run(os.path.join(EXAMPLE, "make_example_sheet.py"), work)
    sheet = os.path.join(work, "example_sheet.png")

    print("Plain white sheet")
    out, count, kit = slice_flow(work, sheet)
    check(count == 4, f"detect finds 4 pieces (found {count})")
    m = kit["panel_main"].get("nine_slice_LTRB")
    check(m is not None and all(28 <= v <= 33 for v in m), f"panel corners are 28-33 px (got {m})")
    check("nine_slice_LTRB" not in kit["icon_coin"], "icon has no 9-slice")
    check(kit["btn_buy"]["engines"]["roblox_SliceCenter"].startswith("Rect.new("), "Roblox SliceCenter is written")
    coin = Image.open(os.path.join(out, "icon_coin.png"))
    check(coin.mode == "RGBA" and coin.getpixel((0, 0))[3] == 0, "background is transparent")
    raw = coin.tobytes()
    halo = [raw[i:i + 4] for i in range(0, len(raw), 4) if raw[i + 3] > 128 and min(raw[i:i + 3]) > 200]
    check(len(halo) == 0, f"no white halo pixels left around the icon ({len(halo)} found)")

    run(os.path.join(SCRIPTS, "preview_slices.py"), os.path.join(out, "ui_kit.json"))
    check(os.path.exists(os.path.join(out, "_stretch_preview.png")), "stretch preview is written")

    built = os.path.join(work, "built.png")
    run(os.path.join(EXAMPLE, "build_screen.py"), out, built)
    text = run(os.path.join(SCRIPTS, "compare.py"), os.path.join(work, "example_mockup.png"), built,
               "--out", os.path.join(work, "compare.png"))
    score = float(text.split("differs: ")[1].split("%")[0])
    check(score < 2.0, f"built screen is close to the mockup ({score}%)")
    same = run(os.path.join(SCRIPTS, "compare.py"), sheet, sheet, "--out", os.path.join(work, "same.png"))
    check("0.0%" in same, "an image compared with itself differs by 0.0%")

    print("Already-transparent sheet with pure black outlines")
    sizes = {}
    for name, bg in (("hard_white.png", (255, 255, 255, 255)), ("hard_clear.png", (0, 0, 0, 0))):
        hard = Image.new("RGBA", (640, 360), bg)
        d = ImageDraw.Draw(hard)
        d.rounded_rectangle([30, 30, 330, 250], radius=26, fill=(31, 45, 99, 255), outline=(0, 0, 0, 255), width=6)
        d.rounded_rectangle([380, 30, 600, 100], radius=22, fill=(70, 180, 90, 255), outline=(0, 0, 0, 255), width=5)
        d.rounded_rectangle([380, 130, 600, 200], radius=22, fill=(45, 135, 62, 255), outline=(0, 0, 0, 255), width=5)
        d.ellipse([440, 240, 530, 330], fill=(244, 200, 46, 255), outline=(0, 0, 0, 255), width=5)
        path = os.path.join(work, name)
        hard.save(path)
        _, count, hkit = slice_flow(work, path)
        check(count == 4, f"{name}: detect finds 4 pieces (found {count})")
        sizes[name] = [hkit[n]["size"] for n in ("panel_main", "btn_buy", "icon_coin")]
    check(sizes["hard_white.png"] == sizes["hard_clear.png"],
          f"dark outlines are kept on a transparent sheet ({sizes['hard_clear.png']} vs {sizes['hard_white.png']})")

    print("Noisy sheet (like AI art)")
    random.seed(7)
    noisy = Image.open(sheet).convert("RGB")
    px = noisy.load()
    for y in range(noisy.size[1]):
        for x in range(noisy.size[0]):
            c = px[x, y]
            if min(c) < 245:
                n = random.randint(-4, 4)
                px[x, y] = tuple(max(0, min(255, v + n)) for v in c)
    nsheet = os.path.join(work, "noisy_sheet.png")
    noisy.save(nsheet)
    _, count, nkit = slice_flow(work, nsheet)
    check(count == 4, f"detect finds 4 pieces (found {count})")
    check(all("nine_slice_LTRB" in nkit[n] for n in ("panel_main", "btn_buy", "btn_buy_pressed")),
          "9-slice is still found with the default tolerance")

    print("2x sheet exported with --scale 0.5")
    big = Image.open(sheet)
    big = big.resize((big.size[0] * 2, big.size[1] * 2), Image.LANCZOS)
    bsheet = os.path.join(work, "sheet_2x.png")
    big.save(bsheet)
    _, count, bkit = slice_flow(work, bsheet, ("--scale", "0.5"))
    check(count == 4, f"detect finds 4 pieces (found {count})")
    bm = bkit["panel_main"].get("nine_slice_LTRB")
    check(bm is not None and all(26 <= v <= 34 for v in bm), f"panel corners stay about the same (got {bm})")

    print("Store sizes")
    store = os.path.join(work, "store")
    run(os.path.join(SCRIPTS, "store_sizes.py"), os.path.join(work, "example_mockup.png"),
        "--preset", "roblox", "--preset", "app_store", "--size", "300x200", "--out", store)
    check(Image.open(os.path.join(store, "roblox_thumbnail.png")).size == (1920, 1080), "Roblox thumbnail is 1920x1080")
    check(Image.open(os.path.join(store, "app_store_icon.png")).mode == "RGB", "App Store icon has no transparency")
    check(Image.open(os.path.join(store, "custom_300x200.png")).size == (300, 200), "custom size works")

    print()
    if failures:
        print(f"{len(failures)} check(s) failed.")
        sys.exit(1)
    print("All checks passed.")


if __name__ == "__main__":
    main()
