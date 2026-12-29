#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the exhaust fire's Studio look: linezerobuild's in-memory
saves and tools/studio/exhaustlook's script. Copy the branch ready/<yours>, which has the real pictures
and sounds.

  python tools/studio/exhaustbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/exhaust.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"exhaustbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


head = "function FlashWarning.start(ctx: any)\n"
swap("src/client/Popups/FlashWarning.luau", head, head + "\tif true then\n\t\treturn\n\tend\n")
# (Its clock can be slowed, to see a flame that lasts a sixth of a second.)
head = "local Exhaust = {}\n"
swap("src/client/Exhaust.luau", head, "local realOs = os\nlocal os = { clock = function(): number\n\treturn if (_G :: any).ExClock then (_G :: any).ExClock() else realOs.clock()\nend }\n" + head)
if (root / "exhaustlook.client.luau").resolve() != (here / "exhaustlook.client.luau"):
    shutil.copy(here / "exhaustlook.client.luau", root / "exhaustlook.client.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD exhaust fire (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("LineZeroTour")
scripts["ExhaustLook"] = {"$path": "exhaustlook.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("exhaustbuild: ready")
