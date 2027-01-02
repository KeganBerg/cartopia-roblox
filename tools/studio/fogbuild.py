#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the fog's Studio check: seabuild's in-memory saves and hour on
demand, the pop-ups off, and tools/studio/fogtour's scripts (it runs by itself, nothing to click).

  python tools/studio/fogbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD fog (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "seabuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
for name, old in (("Popups/FlashWarning.luau", "local function queue(ctx: any)\n"), ("Popups/DailySpin.luau", "function DailySpin.tryOpen(ctx: any)\n"), ("Popups/LoginRewards.luau", "local function tryNow(ctx: any)\n"), ("Popups/FirstWelcome.luau", "function FirstWelcome.start(ctx: any)\n"), ("Popups/Welcome.luau", "function Welcome.start(ctx: any)\n"), ("Popups/Bought.luau", "function Bought.start(ctx: any)\n")):
    f = root / "src/client" / name
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"fogbuild: {name} has changed, look for: {old}")
    f.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD fog (Claude)"
client, server = d["tree"]["StarterPlayer"]["StarterPlayerScripts"], d["tree"]["ServerScriptService"]
client.pop("SeaTour", None)
server.pop("SeaTour", None)
client["FogTour"] = {"$path": "tools/studio/fogtour.client.luau"}
server["FogTour"] = {"$path": "tools/studio/fogtour.server.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("fogbuild: ready")
