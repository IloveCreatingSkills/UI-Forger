#!/usr/bin/env python3
"""Keep the Claude Code and Codex copies of the ui-forger skill in sync.

Source of truth: skills/ui-forger (Claude Code).
1. Copies examples/simple-panel/README.md to
   skills/ui-forger/references/worked_example.md.
2. Mirrors skills/ui-forger/references/, scripts/ and luau/ into
   .agents/skills/ui-forger/ (Codex), including all subfolders (scripts/forge/,
   scripts/forge/themes/). __pycache__ folders and *.pyc files are skipped.
   SKILL.md is not copied: the Codex copy has an extra "Tooling notes (Codex)"
   section on purpose.
3. Checks that the "## 7. Rules" section is identical in both SKILL.md files
   and lists every other line that differs.

    python scripts/sync_skills.py           # sync and report
    python scripts/sync_skills.py --check   # only report; exit 1 if out of sync

Nothing outside the two skill folders is changed, and nothing is uploaded.
"""
import argparse
import filecmp
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLAUDE = os.path.join(ROOT, "skills", "ui-forger")
CODEX = os.path.join(ROOT, ".agents", "skills", "ui-forger")
COPIES = [("examples/simple-panel/README.md", "references/worked_example.md")]
MIRRORED = ["references", "scripts", "luau"]


def rel(path):
    return os.path.relpath(path, ROOT).replace(os.sep, "/")


def copy_if_different(src, dst, check):
    if os.path.exists(dst) and filecmp.cmp(src, dst, shallow=False):
        return 0
    print(("  out of date: " if check else "  update: ") + rel(dst))
    if not check:
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
    return 1


def skipped(name):
    return name == "__pycache__" or name.endswith(".pyc")


def walk_files(base):
    """Relative paths (with /) of every file under base, skipping __pycache__ and *.pyc."""
    found = []
    for folder, dirs, names in os.walk(base):
        dirs[:] = sorted(d for d in dirs if not skipped(d))
        for name in sorted(names):
            if not skipped(name):
                found.append(os.path.relpath(os.path.join(folder, name), base).replace(os.sep, "/"))
    return sorted(found)


def section(path, heading):
    lines = open(path, encoding="utf-8").read().replace("\r\n", "\n").split("\n")
    out, on = [], False
    for line in lines:
        if on and line.startswith("## ") and not line.startswith(heading):
            break
        if line.startswith(heading):
            on = True
        if on:
            out.append(line)
    return "\n".join(out).strip()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="only report, change nothing")
    a = ap.parse_args()
    changed = problems = 0

    print("Step 1: refresh references/ in the Claude skill from examples/")
    for src, dst in COPIES:
        changed += copy_if_different(os.path.join(ROOT, src), os.path.join(CLAUDE, dst), a.check)

    print("Step 2: mirror references/, scripts/ and luau/ into the Codex skill")
    for folder in MIRRORED:
        src_dir = os.path.join(CLAUDE, folder)
        codex_dir = os.path.join(CODEX, folder)
        source_files = walk_files(src_dir)
        for name in source_files:
            changed += copy_if_different(os.path.join(src_dir, name), os.path.join(codex_dir, name), a.check)
        if os.path.isdir(codex_dir):
            for name in walk_files(codex_dir):
                if name not in source_files:
                    print(f"  extra file only in the Codex copy (not removed): {folder}/{name}")
                    problems += 1

    print("Step 3: compare the two SKILL.md files")
    cs, xs = os.path.join(CLAUDE, "SKILL.md"), os.path.join(CODEX, "SKILL.md")
    rc, rx = section(cs, "## 7. Rules"), section(xs, "## 7. Rules")
    if rc and rc == rx:
        print("  OK   '## 7. Rules' identical")
    else:
        print("  DIFF '## 7. Rules' differs or is missing")
        problems += 1
    a_lines = open(cs, encoding="utf-8").read().splitlines()
    b_lines = open(xs, encoding="utf-8").read().splitlines()
    only_claude = [l for l in a_lines if l.strip() and l not in b_lines]
    only_codex = [l for l in b_lines if l.strip() and l not in a_lines]
    print(f"  Lines only in the Claude copy: {len(only_claude)}, only in the Codex copy: {len(only_codex)}")
    for l in only_claude:
        print("    < " + l)
    for l in only_codex:
        print("    > " + l)
    print(f"  Lines: Claude {len(a_lines)}, Codex {len(b_lines)} (keep both under about 150)")
    if only_claude:
        print("  DIFF the Claude copy has lines the Codex copy lacks")
        problems += 1

    mode = " (check only, nothing written)" if a.check else ""
    print(f"\nDone{mode}. Files {'out of date' if a.check else 'updated'}: {changed}. Problems: {problems}.")
    sys.exit(1 if problems or (a.check and changed) else 0)


if __name__ == "__main__":
    main()
