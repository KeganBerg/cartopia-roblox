#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the night's Studio tour of what went in lately (suburbs,
shrubs, the bone chest's smoke, the new cars out in the world, crates, the town's bubbles): hudbuild's
in-memory saves, the pop-ups off, midday, and tools/studio/nighttour's scripts.

  python tools/studio/nightbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD night look (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "hudbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"nightbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


old = "local function tryNow(ctx: any)\n"
swap("src/client/Popups/LoginRewards.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
swap("src/client/CrateScene.luau", "\n\tclock += dt\n", '\n\tdt *= (workspace:GetAttribute("CrRate") or 1) :: number\n\tclock += dt\n')
head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + "    do return 0 end\n")
# (One of the starting town's pizzerias is an arcade, for its joystick over the fuel bubble.)
old = "\t\tself.store.useGame.setState({ tutorial = Tutorial.DONE, level = 12 })\n"
swap("src/server/Towns.luau", old, old + '\t\tfor _, b in self.store.useGame.getState().buildings do\n\t\t\tif b.def == "pizza" then\n\t\t\t\tb.def = "arcade"\n\t\t\t\tbreak\n\t\t\tend\n\t\tend\n')
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD night look (Claude)"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("HudTour")
scripts["CrateLook"] = {"$path": "tools/studio/cratelook.client.luau"}
scripts["NightTour"] = {"$path": "tools/studio/nighttour.client.luau"}
d["tree"]["ServerScriptService"]["NightTour"] = {"$path": "tools/studio/nighttour.server.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("nightbuild: ready")
