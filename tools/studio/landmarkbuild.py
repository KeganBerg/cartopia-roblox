#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the landmarks' Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does) and tools/studio/landmarktour's two scripts.

  python tools/studio/landmarkbuild.py <copy> [quick]      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD landmarks (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
quick = sys.argv[2:] == ["quick"]  # only the Space Center and two launches
if quick:
    sys.argv.pop()
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"landmarkbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# (The towns and the heists' crews, for the tour.)
swap("src/server/init.server.luau", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n;(_G :: any).LkTowns = towns")
swap("src/server/Heists.luau", "\tServer.attach(self, remotes, world, chase, extra)\n", "\t;(_G :: any).LkHeists = self\n\tServer.attach(self, remotes, world, chase, extra)\n")
# (A launch every two minutes instead of ten, so the check sees one.)
swap("src/shared/LandmarkShow.luau", "Show.EVERY = 600", "Show.EVERY = 120")
# (Daily Rewards, the Daily Spin and the flashing lights notice would come up over the town.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
}.items():
    swap(f"src/client/Popups/{name}.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
if quick:
    swap("tools/studio/landmarktour.server.luau", "local QUICK = false", "local QUICK = true")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD landmarks (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["LandmarkTour"] = {"$path": "tools/studio/landmarktour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["LandmarkTour"] = {"$path": "tools/studio/landmarktour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("landmarkbuild: ready")
