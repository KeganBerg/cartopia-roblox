#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the story races' Studio check: in-memory saves instead of
the DataStores (as chasebuild.py does) and tools/studio/trialtour's two scripts, which drive a race
by themselves and print what the server counted.

  python tools/studio/trialbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/trial.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "chasebuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()

def sub(path, old, new):
    f = root / path
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"trialbuild: {path} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")

sub("src/server/init.server.luau", "local story = (require(script.StoryRace) :: any).start(remotes, sideQuests);",
    "local story = (require(script.StoryRace) :: any).start(remotes, sideQuests);\n\t\t(_G :: any).ttStory = { races = story, quests = sideQuests };")
sub("src/client/CarDrive.luau", "local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero",
    "local move: Vector3 = (_G :: any).ttMove or (if controls then controls:GetMoveVector() else Vector3.zero)")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaTrialCheck"
d["tree"]["ServerScriptService"].pop("ChaseTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("ChaseTour")
d["tree"]["ServerScriptService"]["TrialTour"] = {"$path": "tools/studio/trialtour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["TrialTour"] = {"$path": "tools/studio/trialtour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("trialbuild: ready")
