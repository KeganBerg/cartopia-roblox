#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the race scenery's Studio check: in-memory saves instead of
the DataStores (linezerobuild.py) and tools/studio/racetour's script, which flies every race's scenery
at race speed and prints its frame rate, sculpted against plain.

  python tools/studio/racebuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/races.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(path, old, new):
    f = root / path
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"racebuild: {path} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# The strips without a race, and either kind of scenery on demand (workspace's RcPlain).
swap("src/client/DragStrip.luau", "\nreturn DragStrip\n", "\nDragStrip.strip = buildStrip\nfunction DragStrip.dropStrip()\n\tif strip then\n\t\tstrip:Destroy()\n\tend\n\tstrip, stripKey = nil, \"\"\nend\nreturn DragStrip\n")
swap("src/shared/Models/Builder.luau", '	for _, prefix in { "race:scene-", "race:" } do\n', '	for _, prefix in (if workspace:GetAttribute("RcPlain") then { "race:" } else { "race:scene-", "race:" }) do\n')
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaRaceCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["RaceTour"] = {"$path": "tools/studio/racetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("racebuild: ready")
