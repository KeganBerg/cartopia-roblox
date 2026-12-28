#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the main screen's Studio check: linezerobuild's in-memory
saves, a town past the tutorial, the police chases' two scripts and tools/studio/hudtour's.

  python tools/studio/hudbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/hud.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "chasebuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
# (A new town, tutorial done and level 12, so every button and tile shows.)
f = root / "src/server/Towns.luau"
s = f.read_text(encoding="utf-8")
old = "\t\tself.store.useGame.getState().tick(self.now())\n\tend)\n\tself.opening = false\n"
if s.count(old) != 1:
    sys.exit("hudbuild: server/Towns has changed, look for: " + old)
f.write_text(s.replace(old, "\t\tself.store.useGame.setState({ tutorial = Tutorial.DONE, level = 12 })\n" + old), encoding="utf-8", newline="\n")
# (The flashing lights notice comes up over a new player's town.)
f = root / "src/client/Popups/FlashWarning.luau"
s = f.read_text(encoding="utf-8")
old = "local function queue(ctx: any)\n"
if s.count(old) != 1:
    sys.exit("hudbuild: Popups/FlashWarning has changed, look for: " + old)
f.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
# (And the Daily Spin opens itself over the town.)
f = root / "src/client/Popups/DailySpin.luau"
s = f.read_text(encoding="utf-8")
old = "function DailySpin.tryOpen(ctx: any)\n"
if s.count(old) != 1:
    sys.exit("hudbuild: Popups/DailySpin has changed, look for: " + old)
f.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaHudCheck"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["HudTour"] = {"$path": "tools/studio/hudtour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("hudbuild: ready")
