#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the town buildings' fine detail Studio check (client/TownDetail): in-memory
saves (landmarkbuild.py), noon held still (as seabuild.py) and finishtown's streets and tools/studio/towndetail.client.luau.

  python tools/studio/towndetailbuild.py <copy> [recheck]     (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD town (Claude).rbxl"

It runs by itself after Play (about 13 minutes). It prints FAKECHECK: play the place only when it says
real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
recheck = sys.argv[2:] == ["recheck"]  # only the spots put right after the last look, about 5 minutes
if recheck:
    sys.argv.pop()
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "landmarkbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"towndetailbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + '    local held = (workspace :: any):GetAttribute("SeaPhase")\n    if held then\n        return held\n    end\n')
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD town (Claude)"
d["tree"]["ServerScriptService"].pop("LandmarkTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LandmarkTour")
d["tree"]["ServerScriptService"]["FinishTown"] = {"$path": "tools/studio/finishtown.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["FinishTown"] = {"$path": "tools/studio/towndetail.client.luau"}
# (Glass towers in place of some of finishtown's shops.)
for old, new in (
    ('{ "diner", 5, 10, 1 }', '{ "tires", 5, 10, 6 }'), ('{ "bowling", 9, 10, 3 }', '{ "offices", 9, 10, 8 }'), ('{ "police", 14, 10, 1 }', '{ "police", 14, 10, 9 }'),
    ('{ "condos", 12, 12, 3 }', '{ "condos", 12, 12, 8 }'), ('{ "villa", 5, 5, 1 }', '{ "glasstower", 5, 5, 3 }'),
    ('{ "cinema", 7, 5, 1 }', '{ "hospital", 7, 5, 8 }'), ('{ "garage", 13, 5, 1 }', '{ "glasstower", 13, 5, 10 }'),
    # (And what players place by the road: shared/StreetDetail.)
    ('{ "motel", 16, 10, 1 }', '{ "hq", 16, 10, 8 }, { "bench", 18, 10, 1 }, { "busstop", 19, 10, 1 }'),
    ('{ "showroom", 15, 5, 1 }', '{ "showroom", 15, 5, 1 }, { "billboard", 17, 5, 1 }, { "picnic", 19, 5, 1 }'),
    # (And their parks: shared/ParkDetail.)
    ('{ "coffee", 18, 12, 1 },', '{ "coffee", 18, 12, 1 }, { "pond", 5, 15, 4 }, { "playground", 8, 15, 1 }, { "flagpole", 11, 15, 1 }, { "flowers", 12, 15, 1 }, { "hedge", 13, 15, 1 }, { "clocktower", 14, 15, 2 }, { "statue", 15, 15, 1 }, { "gazebo", 16, 15, 1 }, { "fountain", 17, 15, 5 }, { "tree", 18, 15, 1 }, { "arch", 11, 17, 1 }, { "hotdog", 13, 17, 1 }, { "fence", 15, 17, 1 },'),
):
    swap("tools/studio/finishtown.server.luau", old, new)
if recheck:
    swap("tools/studio/towndetail.client.luau", "local RECHECK = false", "local RECHECK = true")
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("towndetailbuild: ready")
