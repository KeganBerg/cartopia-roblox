#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the wet roads' Studio check (client/WetRoads, client/RainGlass):
in-memory saves instead of the DataStores (as linezerobuild.py does), weather and time of day the tour sets,
and tools/studio/wettour's two scripts. Use the branch ready/<branch>: it has the pictures and Catalog.PANES.

  python tools/studio/wetbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/wet.rbxl

Add --quick for the pictures alone, without the frame times (about 5 minutes).

Press Play and leave the window in front: it runs by itself for about 9 minutes and prints WETEND. It
prints WETSHOT <name> when a view is worth a picture, and holds it for 2 seconds.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
quick = "--quick" in sys.argv
if quick:
    sys.argv.remove("--quick")
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "motionbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"wetbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# Midday, or midnight while the tour asks for it.
head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + '    do return if workspace:GetAttribute("WetNight") then 0.5 else 0 end\n')
if quick:
    swap("tools/studio/wettour.server.luau", 'pad.Name = "WetPad"\n', 'pad.Name = "WetPad"\nworkspace:SetAttribute("WetQuick", true)\n')
# The tour's own weather.
line = "\tlocal w = TownWeather.now(now)\n"
swap("src/client/TownWeather.luau", line, line + """	local sky = workspace:GetAttribute("WetSky")
	if sky then
		w = table.clone(w)
		w.wet, w.rain = if sky == "rain" then 1 else 0, if sky == "rain" then 1 else 0
		w.cover, w.snow = if sky == "slush" then 1 else 0, if sky == "slush" then 0.6 else 0
		w.cloud = if sky == "dry" then 0 else 0.8
	end
""")
# Nothing may open over the view: a fresh save gets the welcome gift, the tutorial, Daily Rewards, the spin;
# "Purchase successful!" (Bought) covered another check.
for name in ("FirstWelcome", "Welcome", "Tutorial", "LoginRewards", "DailySpin", "Tips", "Recap", "Story", "Bought"):
    line = f"function {name}.start(ctx: any)\n"
    swap(f"src/client/Popups/{name}.luau", line, line + "\tdo return end\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD wet roads (Claude)"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("MotionTour")
d["tree"]["ServerScriptService"]["WetTour"] = {"$path": "tools/studio/wettour.server.luau"}
scripts["WetTour"] = {"$path": "tools/studio/wettour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("wetbuild: ready")
