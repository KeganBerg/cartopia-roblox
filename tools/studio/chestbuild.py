#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the bone chest trail's Studio check: in-memory saves instead
of the DataStores (as linezerobuild.py does), the flashing lights notice skipped, midday (or midnight,
for the tour's night stop), and tools/studio/chesttour's scripts.

  python tools/studio/chestbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD bone chest (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"chestbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + "    do return if workspace:GetAttribute(\"ChNight\") then 0.5 else 0 end\n")
swap("src/client/Popups/FlashWarning.luau", "if not Prefs.loaded or Prefs.get().flashHide then", "if true then")
# (The quests' record, for the tour.)
swap("src/server/Mine.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).MpServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
for side in ("server", "client"):
    shutil.copy(here / f"chesttour.{side}.luau", root / f"chesttour.{side}.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD bone chest (Claude)"
server, client = d["tree"]["ServerScriptService"], d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
server.pop("LineZeroTour")
client.pop("LineZeroTour")
server["ChestTour"] = {"$path": "chesttour.server.luau"}
client["ChestTour"] = {"$path": "chesttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("chestbuild: ready")
