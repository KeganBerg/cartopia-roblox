#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the prize cards' Studio check: linezerobuild's in-memory
saves, tools/studio/cardrate's script, and an older client/SceneBg beside the new one to compare with.

  git show <commit>:src/client/SceneBg.luau > <copy>/old.luau
  python tools/studio/cardratebuild.py <copy> <copy>/old.luau      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/cardrate.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) != 3:
    sys.exit(__doc__)
root, old = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)


def swap(text, a, b):
    if text.count(a) != 1:
        sys.exit(f"cardratebuild: expected once, found {text.count(a)} times: {a!r}")
    return text.replace(a, b)


def write(path, text):
    path.write_text(text, encoding="utf-8", newline="\n")


# Each times its own work; a picture this commit adds has no id yet, so another stands in for it.
timed = lambda call: f"local T = os.clock()\n\t\t\t{call}\n\t\t\t_G.CardWork = (_G.CardWork or 0) + os.clock() - T"
new = (root / "src/client/SceneBg.luau").read_text(encoding="utf-8")
write(root / "src/client/SceneBg.luau", swap(new, "\t\t\tstep()\n\t\tend)", "\t\t\t" + timed("step()") + "\n\t\tend)"))
write(root / "src/client/SceneBgOld.luau", swap(old, "\t\t\t\tstep(os.clock())", "\t\t\t\t" + timed("step(os.clock())")))
p = root / "src/shared/AuraTextures.luau"
lines, spare = p.read_text(encoding="utf-8"), None
glow = next(l for l in lines.splitlines() if l.strip().startswith("glow = ")).split("id = ")[1].split(" ")[0]
write(p, lines.replace("id = 0 ", f"id = {glow} "))
p = root / "src/client/Popups/SecretPrize.luau"
write(p, swap(p.read_text(encoding="utf-8"), "local SceneBg = require(script.Parent.Parent.SceneBg) :: any",
    'local SceneBg: any = setmetatable({}, { __index = function(_, k) return (require(script.Parent.Parent[if workspace:GetAttribute("OldCards") then "SceneBgOld" else "SceneBg"]) :: any)[k] end })'))
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaCardRate"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CardRate"] = {"$path": "tools/studio/cardrate.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
