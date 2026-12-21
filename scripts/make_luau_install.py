#!/usr/bin/env python3
"""Write the Studio install parts for the Route C Luau kit.

skills/ui-forger/luau/UIForgerKit.luau is cut at line ends into parts of about
26 KB (each file stays under the 30,000-character output limit of common agent shells): skills/ui-forger/luau/install/partN.luau. Each part is one complete
execute_luau snippet for the Studio MCP (Edit data model):
  part 1 replaces ReplicatedStorage.UIForgerKit with a new ModuleScript,
  later parts append to its Source,
  the last part checks the whole module, requires it, runs Kit.selfTest()
  and prints "UIForgerKit <version> OK".
Every part first checks its own text (a checksum that ignores spaces, tabs and
line ends), so a part that was not copied exactly stops with a clear message
instead of breaking the module. Sending a part twice is harmless.

    python scripts/make_luau_install.py           # write the parts
    python scripts/make_luau_install.py --check   # only compare; exit 1 if out of date

It also writes skills/ui-forger/luau/UIForgerKit.rbxmx, the same module as a model file the
user inserts once in Studio (Insert from File), so no code has to pass through a model.

Standard library only. Only that file and skills/ui-forger/luau/install/ are written.
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODULE = os.path.join(ROOT, "skills", "ui-forger", "luau", "UIForgerKit.luau")
OUT = os.path.join(ROOT, "skills", "ui-forger", "luau", "install")
MODEL = os.path.join(ROOT, "skills", "ui-forger", "luau", "UIForgerKit.rbxmx")
TARGET = 25000  # bytes of module text per part (part files stay under 30,000 characters)

SIG_LUAU = """local function sig(s: string): string
\tlocal h, n = 0, 0
\tfor i = 1, #s do
\t\tlocal b = string.byte(s, i)
\t\tif b > 32 then
\t\t\tn += 1
\t\t\th = (h * 31 + b) % 2147483647
\t\tend
\tend
\treturn n .. ":" .. h
end"""


def sig(text):
    """Same checksum as the Luau sig(): bytes above 32 only, so tabs, spaces and line ends do not count."""
    h = n = 0
    for b in text.encode("utf-8"):
        if b > 32:
            n += 1
            h = (h * 31 + b) % 2147483647
    return "%d:%d" % (n, h)


def read_module():
    with open(MODULE, encoding="utf-8", newline="") as f:
        text = f.read()
    if "\r" in text:
        raise SystemExit("UIForgerKit.luau must use LF line ends")
    if not text.endswith("\n"):
        text += "\n"
    return text


def version_of(text):
    m = re.search(r'Kit\.Version = "([^"]+)"', text)
    return m.group(1) if m else "?"


def split(text):
    chunks, cur, size = [], [], 0
    for line in text.splitlines(keepends=True):
        cur.append(line)
        size += len(line.encode("utf-8"))
        if size >= TARGET:
            chunks.append("".join(cur))
            cur, size = [], 0
    if cur:
        chunks.append("".join(cur))
    return chunks


def bracket_for(chunk):
    level = 4
    while ("]" + "=" * level + "]") in chunk:
        level += 1
    return "=" * level


def render(k, n, chunk, full_sig, version):
    eq = bracket_for(chunk)
    nxt = "Then send part %d." % (k + 1) if k < n else "This is the last part."
    head = [
        "-- UIForgerKit %s install, part %d of %d. Send this whole file, unchanged, as the" % (version, k, n),
        "-- code of ONE execute_luau call (datamodel_type \"Edit\"). %s" % nxt,
        "local PART, PARTS = %d, %d" % (k, n),
        "local CODE = [%s[" % eq,
    ]
    body = chunk + "]%s]" % eq
    tail = [SIG_LUAU, 'local RS = game:GetService("ReplicatedStorage")',
            'assert(sig(CODE) == "%s", "UIForgerKit install part " .. PART .. " was not copied exactly. Read the file again and send it unchanged.")' % sig(chunk)]
    if k == 1:
        tail += [
            'local old = RS:FindFirstChild("UIForgerKit")',
            "if old then",
            "\told:Destroy()",
            "end",
            'local m = Instance.new("ModuleScript")',
            'm.Name = "UIForgerKit"',
            "m.Source = CODE",
            'm:SetAttribute("UIForgerInstall", 1)',
            "m.Parent = RS",
        ]
    else:
        tail += [
            'local m: any = RS:FindFirstChild("UIForgerKit")',
            'assert(m and m:IsA("ModuleScript"), "UIForgerKit: send install part 1 first")',
            'local done = m:GetAttribute("UIForgerInstall")',
        ]
    if k < n:
        if k > 1:
            tail += [
                "if done ~= PART then",
                '\tassert(done == PART - 1, "UIForgerKit: send install part " .. ((done or 0) + 1) .. " first")',
                "\tm.Source ..= CODE",
                '\tm:SetAttribute("UIForgerInstall", PART)',
                "end",
            ]
        tail.append('local msg = "UIForgerKit install part " .. PART .. " of " .. PARTS .. " OK. Now send part " .. (PART + 1) .. "."')
        tail.append('print(msg)')
        tail.append('return msg')
    else:
        if n > 1:
            tail += [
                "if done ~= nil then",
                '\tassert(done == PART - 1, "UIForgerKit: send install part " .. (done + 1) .. " first")',
                "\tm.Source ..= CODE",
                "end",
            ]
        tail += [
            'assert(sig(m.Source) == "%s", "UIForgerKit: the module does not match. Send part 1 again, then every part in order.")' % full_sig,
            'm:SetAttribute("UIForgerInstall", nil)',
            "local loaded, Kit = pcall(require, m)",
            'assert(loaded, "UIForgerKit did not load: " .. tostring(Kit))',
            "local passed, report = Kit.selfTest()",
            "print(report)",
            'assert(passed, "UIForgerKit self-test failed, see the lines above")',
            'local msg = "UIForgerKit " .. Kit.Version .. " OK: ReplicatedStorage.UIForgerKit is installed."',
            'print(msg)',
            'return report .. "\\n" .. msg',
        ]
    return "\n".join(head) + "\n" + body + "\n" + "\n".join(tail) + "\n"


def build():
    text = read_module()
    chunks = split(text)
    assert "".join(chunks) == text
    full = sig(text)
    version = version_of(text)
    n = len(chunks)
    return {"part%d.luau" % (i + 1): render(i + 1, n, c, full, version) for i, c in enumerate(chunks)}


def render_model(text):
    """A Studio model file holding the kit as a ModuleScript (right-click > Insert from File)."""
    cdata = text.replace("]]>", "]]]]><![CDATA[>")
    return ('<roblox version="4">\n'
            '\t<Item class="ModuleScript" referent="RBX0">\n'
            '\t\t<Properties>\n'
            '\t\t\t<string name="Name">UIForgerKit</string>\n'
            '\t\t\t<ProtectedString name="Source"><![CDATA[' + cdata + ']]></ProtectedString>\n'
            '\t\t</Properties>\n'
            '\t</Item>\n'
            '</roblox>\n')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="only compare, write nothing")
    a = ap.parse_args()
    parts = build()
    stale = 0
    existing = sorted(f for f in os.listdir(OUT) if f.endswith(".luau")) if os.path.isdir(OUT) else []
    for name, text in parts.items():
        path = os.path.join(OUT, name)
        current = open(path, encoding="utf-8", newline="").read() if os.path.exists(path) else None
        if current != text:
            stale += 1
            print(("  out of date: " if a.check else "  write: ") + name)
            if not a.check:
                os.makedirs(OUT, exist_ok=True)
                with open(path, "w", encoding="utf-8", newline="") as f:
                    f.write(text)
    for name in existing:
        if name not in parts:
            stale += 1
            print(("  extra part: " if a.check else "  remove: ") + name)
            if not a.check:
                os.remove(os.path.join(OUT, name))
    model = render_model(read_module())
    current = open(MODEL, encoding="utf-8", newline="").read() if os.path.exists(MODEL) else None
    if current != model:
        stale += 1
        print(("  out of date: " if a.check else "  write: ") + os.path.basename(MODEL))
        if not a.check:
            with open(MODEL, "w", encoding="utf-8", newline="") as f:
                f.write(model)
    sizes = ", ".join("%s %d KB" % (k, len(v.encode("utf-8")) // 1024) for k, v in parts.items())
    print("Parts: %d (%s). %s: %d." % (len(parts), sizes, "Out of date" if a.check else "Changed", stale))
    sys.exit(1 if (a.check and stale) else 0)


if __name__ == "__main__":
    main()