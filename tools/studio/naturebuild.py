#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the countryside plants' Studio check: in-memory saves instead
of the DataStores (as linezerobuild.py does), the season asked for, midday, and tools/studio/naturetour's
scripts. Build it from two commits (with and without the plants) and two seasons to compare them.

  python tools/studio/naturebuild.py <copy> <winter|summer>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/nature.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 3 or sys.argv[2] not in ("winter", "summer"):
    sys.exit(__doc__)
season = sys.argv.pop()
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"naturebuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


swap("src/shared/Models/Catalog.luau", 'Catalog.SEASON = "winter"', f'Catalog.SEASON = "{season}"')
head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + "    do return 0 end\n")
swap("src/client/Popups/FlashWarning.luau", "if not Prefs.loaded or Prefs.get().flashHide then", "if true then")
for side in ("server", "client"):
    shutil.copy(here / f"naturetour.{side}.luau", root / f"naturetour.{side}.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = f"CartopiaNature{season.title()}"
server, client = d["tree"]["ServerScriptService"], d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
server.pop("LineZeroTour")
client.pop("LineZeroTour")
server["NatureTour"] = {"$path": "naturetour.server.luau"}
client["NatureTour"] = {"$path": "naturetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("naturebuild: ready,", season)
