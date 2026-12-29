#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the crate openings' Studio check: linezerobuild's in-memory
saves and tools/studio/cratelook's script, with a rate the depot's clock can be slowed or stopped by.

  python tools/studio/cratebuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD crates (Claude).rbxl"

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)

p = root / "src/client/CrateScene.luau"
s, tick = p.read_text(encoding="utf-8"), "\n\tclock += dt\n"
if s.count(tick) != 1:
    sys.exit(f"cratebuild: expected the scene's clock once, found it {s.count(tick)} times")
s = s.replace(tick, '\n\tdt *= (workspace:GetAttribute("CrRate") or 1) :: number\n\tclock += dt\n')
p.write_text(s, encoding="utf-8", newline="\n")
# (What opens by itself on joining would come up over the depot.)
for name, old in {
    "FlashWarning": "local function queue(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "LoginRewards": "local function tryNow(ctx: any)\n",
}.items():
    p = root / f"src/client/Popups/{name}.luau"
    s = p.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"cratebuild: Popups/{name} has changed, look for: {old}")
    p.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD crates (Claude)"
for place in (d["tree"]["ServerScriptService"], d["tree"]["StarterPlayer"]["StarterPlayerScripts"]):
    place.pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CrateLook"] = {"$path": "tools/studio/cratelook.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
