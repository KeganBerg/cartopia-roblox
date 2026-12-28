#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the lighting's Studio check: in-memory saves instead of the
DataStores and the hour on demand (as seabuild.py does), the old light beside the new one to switch
between, and tools/studio/lighttour's script.

  python tools/studio/lightbuild.py <copy> <old DayNight.luau>      (the copy under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD lighting (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 3:
    sys.exit(__doc__)
old = pathlib.Path(sys.argv.pop()).read_text(encoding="utf-8")
runpy.run_path(str(here / "seabuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
OLD = '(workspace:GetAttribute("LightOld") == true)'


def swap(name, a, b):
    f = root / "src/client" / name
    s = f.read_text(encoding="utf-8")
    if s.count(a) != 1:
        sys.exit(f"lightbuild: {name} has changed, look for: {a}")
    f.write_text(s.replace(a, b), encoding="utf-8", newline="\n")


(root / "src/client/DayNightOld.luau").write_text(old, encoding="utf-8", newline="\n")
swap("DayNight.luau", "\tlight(now)\n\tplaceGrade()\n", f"""\tif {OLD} then
\t\tlocal was = require(script.Parent.DayNightOld) :: any
\t\twas.desert, was.tropic, was.snowcrest = DayNight.desert, DayNight.tropic, DayNight.snowcrest
\t\twas.apply(now)
\t\tlocal sunRays: any = Lighting:FindFirstChild("Rays")
\t\tif sunRays then
\t\t\tsunRays.Enabled = false
\t\tend
\telse
\t\tlight(now)
\tend
\tplaceGrade()
\tLighting.ExposureCompensation += workspace:GetAttribute("LightLift") or 0
""")
swap("TownWeather.luau", "return v - 0.1 * c", f"return v - (if {OLD} then 0.2 else 0.1) * c")
swap("TownWeather.luau", "math.min(v, 0))", f"if {OLD} then -9 else math.min(v, 0))")
swap("TownWeather.luau", "(1 + 0.1 * c)", f"(1 + (if {OLD} then 0.3 else 0.1) * c)")
swap("CarLamps.luau", "local dark = night", f"local dark = not {OLD} and night")
# (The flashing lights notice and the Daily Spin come up over the town.)
for name, old in (("Popups/FlashWarning.luau", "local function queue(ctx: any)\n"), ("Popups/DailySpin.luau", "function DailySpin.tryOpen(ctx: any)\n")):
    swap(name, old, old + "\tif true then\n\t\treturn\n\tend\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD lighting (Claude)"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["LightTour"] = {"$path": "tools/studio/lighttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("lightbuild: ready")
