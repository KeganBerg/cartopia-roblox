#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the suburbs' Studio check: in-memory saves (linezerobuild.py),
no flashing lights notice, a TEST BUILD label and tools/studio/suburbtour's script.

  python tools/studio/suburbbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/suburbs.rbxl

The copy can be an older commit, to compare frame rates. It prints FAKECHECK: play the place only
when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")
root = pathlib.Path(sys.argv[1]).resolve()
f = root / "src/client/Popups/FlashWarning.luau"
s = f.read_text(encoding="utf-8")
head = "function FlashWarning.start(ctx: any)\n"
if s.count(head) != 1:
    sys.exit("suburbbuild: FlashWarning has changed")
f.write_text(s.replace(head, head + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
for side in ("client", "server"):
    mine, copy = here / f"suburbtour.{side}.luau", root / f"tools/studio/suburbtour.{side}.luau"
    if mine != copy:
        shutil.copy(mine, copy)
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaSuburbCheck"
del d["tree"]["ServerScriptService"]["LineZeroTour"]
d["tree"]["ServerScriptService"]["SuburbTour"] = {"$path": "tools/studio/suburbtour.server.luau"}
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
del scripts["LineZeroTour"]
scripts["SuburbTour"] = {"$path": "tools/studio/suburbtour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("suburbbuild: ready")
