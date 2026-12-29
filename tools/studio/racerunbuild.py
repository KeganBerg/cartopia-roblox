#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into a check that runs real races by itself: racefilmbuild's
in-memory saves and skipped flashing lights warning, and tools/studio/racerun's script.

  python tools/studio/racerunbuild.py <copy> [main]      (the copy must be under the temp folder;
                                                   main: only the Daily Run page and Main Street)
  rojo build <copy> -o <copy>/racerun.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("racefilmbuild.py")), str(root)]).returncode:
    sys.exit(1)


def swap(path, old, new):
    f = root / path
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"racerunbuild: {path} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# What the check needs in its hands: the menu's context, and a drag race's pedals.
swap("src/client/Hud.luau", "\tHud.open = ctx.open\n", "\tHud.open = ctx.open\n\t;(Hud :: any).ctx = ctx\n")
swap("src/client/DragStrip.luau", '\tRunService:BindToRenderStep("DragStrip"', '''\t(DragStrip :: any).hands = {
\t\tdown = pressDown,
\t\tup = pressUp,
\t\tboost = fireBoost,
\t\tclose = close,
\t\tgone = function()
\t\t\treturn r.me.launched or (counting and r.tick > DragRace.GO_TICK)
\t\tend,
\t}
\tRunService:BindToRenderStep("DragStrip"''')
old = "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))"
swap("src/server/init.server.luau", old, old + "\n;(_G :: any).RrTowns = towns")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaRaceRun"
if sys.argv[2:] == ["main"]:
    d["tree"]["ReplicatedStorage"].setdefault("$attributes", {})["RaceRunOnly"] = "main"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("RaceFilmCheck")
for tree in (scripts, d["tree"]["ServerScriptService"]):
    tree.pop("LineZeroTour", None)
d["tree"]["ServerScriptService"]["RaceRun"] = {"$path": "tools/studio/racerun.server.luau"}
scripts["RaceRun"] = {"$path": "tools/studio/racerun.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("racerunbuild: ready")
