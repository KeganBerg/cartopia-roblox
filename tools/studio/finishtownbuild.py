#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the town finishes' Studio check (shared/TownFinish): in-memory
saves (landmarkbuild.py), noon held still (as seabuild.py) and tools/studio/finishtown's two scripts.

  python tools/studio/finishtownbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD town (Claude).rbxl"

It runs by itself after Play (about 5 minutes). It prints FAKECHECK: play the place only when it says
real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "landmarkbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"finishtownbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + '    local held = (workspace :: any):GetAttribute("SeaPhase")\n    if held then\n        return held\n    end\n')
# (What each piece became, so the screen can put the plain one back and compare.)
mark = "\t\t\tp.Material = (Enum.Material :: any)[m]\n"
swap("src/shared/TownFinish.luau", mark, mark + '\t\t\tp:SetAttribute("Finish", m)\n')
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD town (Claude)"
d["tree"]["ServerScriptService"].pop("LandmarkTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LandmarkTour")
d["tree"]["ServerScriptService"]["FinishTown"] = {"$path": "tools/studio/finishtown.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["FinishTown"] = {"$path": "tools/studio/finishtown.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("finishtownbuild: ready")
