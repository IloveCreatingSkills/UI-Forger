# Contributing

Thanks for helping. Issues and pull requests are welcome, especially reports of where the scripts got a real sheet wrong, and notes from anyone who wired the pieces into an engine.

## Ground rules

- Keep it generic. No private project names, personal paths, usernames or e-mail addresses in any file.
- The Pillow scripts need only Python 3 and Pillow. Forge mode (`skills/ui-forger/scripts/forge/`) needs only the Python standard library. Please do not add other dependencies to either.
- Keep both `SKILL.md` files under about 150 lines.
- Add a line to `docs/CHANGELOG.md` for every change that alters a script's output or the method.
- The `## 7. Rules` section must stay word-for-word identical in `skills/ui-forger/SKILL.md` and `.agents/skills/ui-forger/SKILL.md`.
- The Codex copy has an extra `Tooling notes (Codex)` section. Keep it.
- Do not claim a result you did not check (for example an engine you did not open, or a Codex run you did not do).

## Before a pull request

Run from the repo root:

```bash
python tests/smoke_test.py                      # Route A, needs Pillow
python -m unittest discover -s tests/forge     # forge mode, standard library only
python scripts/sync_skills.py
```

`smoke_test.py` draws test sheets in a temporary folder and checks every script (pieces found, 9-slice margins, transparency, edge halos, the stretch preview, the compare score, store sizes). `sync_skills.py` copies the example and the scripts into both skill folders and reports any difference between the two `SKILL.md` files. Use `--check` to only report. `tests/forge/` tests the forge toolkit (including `forge_to_ui_kit.py`); if you change a script in `scripts/forge/`, run it and add a test. `sync_skills.py` also mirrors subfolders (`scripts/forge/`, `scripts/forge/themes/`) into the Codex copy and skips `__pycache__`.

If you changed a script's output, re-run the commands in `examples/simple-panel/README.md` from that folder and update the README if the numbers changed.

## Keeping the two skill copies in sync

The Claude Code copy (`skills/ui-forger/`) is the source of truth. `examples/simple-panel/README.md` is the source for `references/worked_example.md`. `sync_skills.py` mirrors `references/` and `scripts/` into `.agents/skills/ui-forger/` but never overwrites the Codex `SKILL.md`.

## Issues and pull requests

Please use the issue templates in `.github/ISSUE_TEMPLATE/` (bug report, feature request) and the pull request template. They ask for your agent, your engine and the images that show the problem.

## Roadmap

- Wire the example pieces into Unity, Godot and Unreal and confirm the steps in `references/engines.md` (they are written from the engines' docs and are not tested yet).
- Test the method on real image-generator sheets and add a real before/after picture to the README. It will only be added once a real one exists.
- Better 9-slice for pieces with a gradient or a texture in the middle (today they need margins by hand).
- Test the Codex path (`.agents/skills`, `AGENTS.md`). Reports from Codex users are very welcome.
