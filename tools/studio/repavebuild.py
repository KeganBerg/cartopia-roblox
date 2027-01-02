#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the repaving Studio check (client/RoadCare): towndetailbuild.py's town with
roads old enough to be worn, and tools/studio/repave.client.luau.

  python tools/studio/repavebuild.py <copy>     (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD repaving (Claude).rbxl"

After Play it prints CLICK <what> <x> <y> where the mouse should really click (it waits 40 seconds, then goes on by
itself and says MISSED), and SURFSHOT <name> for each picture. About 5 minutes. It prints FAKECHECK: play the
place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "towndetailbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()

f = root / "src/shared/RoadCare.luau"
s = f.read_text(encoding="utf-8")
old = "RoadCare.NEW_LEVEL = 5"
if s.count(old) != 1:
    sys.exit("repavebuild: RoadCare.luau has changed")
f.write_text(s.replace(old, "RoadCare.NEW_LEVEL = 0"), encoding="utf-8", newline="\n")
# (The finish town's roads are laid as it goes in, so they'd all be today's: not noticed here.)
old = "if before and not before[k] then"
s = f.read_text(encoding="utf-8")
if s.count(old) != 1:
    sys.exit("repavebuild: RoadCare.luau's sync has changed")
f.write_text(s.replace(old, "if false then"), encoding="utf-8", newline="\n")

p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD repaving (Claude)"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["FinishTown"] = {"$path": "tools/studio/repave.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("repavebuild: ready")
