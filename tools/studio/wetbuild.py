#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the wet roads' Studio check (client/WetRoads, client/RainGlass):
in-memory saves instead of the DataStores (as linezerobuild.py does), weather and time of day the tour sets,
and tools/studio/wettour's two scripts. Use the branch ready/<branch>: it has the pictures and Catalog.PANES.

  python tools/studio/wetbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/wet.rbxl

Press Play and leave the window in front: it runs by itself for about 9 minutes and prints WETEND. It
prints WETSHOT <name> when a view is worth a picture, and holds it for 2 seconds.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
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
# Nothing may open over the view: a fresh save gets the welcome gift, the tutorial, Daily Rewards, the spin.
for name in ("FirstWelcome", "Welcome", "Tutorial", "LoginRewards", "DailySpin", "Tips", "Recap", "Story"):
    line = f"function {name}.start(ctx: any)\n"
    swap(f"src/client/Popups/{name}.luau", line, line + "\tdo return end\n")
# (The tour looks at the mist at other sizes.)
size = "\te.Size = NumberSequence.new({\n\t\tNumberSequenceKeypoint.new(0, 1.6, 0.4),\n\t\tNumberSequenceKeypoint.new(0.35, 4.2, 0.9),\n\t\tNumberSequenceKeypoint.new(1, 6.6, 1.2),\n"
swap("src/client/WetRoads.luau", size, "\tlocal S = workspace:GetAttribute(\"WetSize\") or 1\n" + size.replace(", 1.6, 0.4", ", 1.6 * S, 0.4 * S").replace(", 4.2, 0.9", ", 4.2 * S, 0.9 * S").replace(", 6.6, 1.2", ", 6.6 * S, 1.2 * S").replace("(0, 1.6 *", "(0, 1.6 *"))
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD wet roads (Claude)"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("MotionTour")
d["tree"]["ServerScriptService"]["WetTour"] = {"$path": "tools/studio/wettour.server.luau"}
scripts["WetTour"] = {"$path": "tools/studio/wettour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("wetbuild: ready")
