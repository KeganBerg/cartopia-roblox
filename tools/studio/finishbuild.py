#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the race finishes' Studio check: linezerobuild's in-memory
saves and tools/studio/finishcheck's script, which drives a drag, a lap and a kart race by itself.

  python tools/studio/finishbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD win screens (Claude).rbxl"

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()

def sub(path, old, new):
    f = root / path
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"finishbuild: {path} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")

a = "function FirstWelcome.start(ctx: any)\n"
sub("src/client/Popups/FirstWelcome.luau", a, a + "\t(_G :: any).FcCtx = ctx\n")
sub("src/client/CarDrive.luau", "local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero",
    "local move: Vector3 = (_G :: any).FcMove or (if controls then controls:GetMoveVector() else Vector3.zero)")
shutil.copy(here / "finishcheck.client.luau", root / "finishcheck.client.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD win screens (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["FinishCheck"] = {"$path": "finishcheck.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("finishbuild: ready")
