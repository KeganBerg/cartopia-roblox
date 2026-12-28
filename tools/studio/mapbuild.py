#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the maps' Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), test players who are friends, and tools/studio/maptour's scripts.

  python tools/studio/mapbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/map.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"mapbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# (The quests' record, for the tour.)
swap("src/server/Mine.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).MpServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
# (Studio's Player1 and Player2 are nobody's friends.)
swap("src/server/init.server.luau", "local function areFriends(a: Player, b: number): boolean\n", "local function areFriends(a: Player, b: number): boolean\n\tif b < 0 then\n\t\treturn true\n\tend\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaMapCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MapTour"] = {"$path": "tools/studio/maptour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MapTour"] = {"$path": "tools/studio/maptour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("mapbuild: ready")
