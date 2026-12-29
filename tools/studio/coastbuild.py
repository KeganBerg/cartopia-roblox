#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Coast to Coast's Studio check: linezerobuild's in-memory
saves and tools/studio/coasttour's two scripts, which do it all by themselves after Play.

  python tools/studio/coastbuild.py <copy> race     the whole race driven at the car's own speed (about
      9 minutes): four pit stops, the frame rate by stage, the win screen, the Sunchaser handed over,
      then a look round every pit and both arches
  python tools/studio/coastbuild.py <copy> phone    each stage at a phone's detail, driven with the
      race on and off, in the Sunchaser with the Sunrise paint (about 5 minutes)
  rojo build <copy> -o "<copy>/TEST BUILD coast (Claude).rbxl"

Read the COAST lines. Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 3 or sys.argv[2] not in ("race", "phone"):
    sys.exit(__doc__)
mode = sys.argv.pop()
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"coastbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


old = "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))"
swap("src/server/init.server.luau", old, old + "\n;(_G :: any).CtTowns = towns")
# (The tour's hands on the wheel and the boost.)
old = "local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero"
swap("src/client/CarDrive.luau", old, "local move: Vector3 = if (CarDrive :: any).auto then (CarDrive :: any).auto() elseif controls then controls:GetMoveVector() else Vector3.zero")
swap("src/client/GetIn.luau", "return shiftHeld or buttonOn", "return shiftHeld or buttonOn or CarDrive.autoBoost == true")
# (Daily Rewards, the Daily Spin and the flashing lights notice would come up over it all.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
}.items():
    swap(f"src/client/Popups/{name}.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
swap("src/client/Hud.luau", "\tHud.open = ctx.open\n", "\tHud.open = ctx.open\n\t;(Hud :: any).ctx = ctx\n")
if mode == "race":
    # (Gold whatever the time, so the prizes are handed over for real.)
    old = "function CoastRace.medal(pi: number, secs: number): string?\n"
    swap("src/shared/CoastRace.luau", old, old + "\tif secs < 3000 then\n\t\treturn \"gold\"\n\tend\n")
else:
    # (It hops from stage to stage, in the forecast with the tornado.)
    for old, new in {
        "CoastRace.JUMP = 400": "CoastRace.JUMP = 1e9",
        "CoastRace.LOST = 6": "CoastRace.LOST = 1e9",
        "CoastRace.IDLE = 150": "CoastRace.IDLE = 1e9",
        "local i = week % #CoastRace.FORECASTS + 1": "local i = 1",
    }.items():
        swap("src/shared/CoastRace.luau", old, new)
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD coast (Claude)"
tree = d["tree"]
tree["ServerScriptService"].pop("LineZeroTour")
tree["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
tree["ServerScriptService"]["CoastTour"] = {"$path": "tools/studio/coasttour.server.luau"}
tree["StarterPlayer"]["StarterPlayerScripts"]["CoastTour"] = {"$path": "tools/studio/coasttour.client.luau"}
tree["ReplicatedStorage"].setdefault("$attributes", {})["CoastTour"] = mode
if mode == "phone":
    tree.setdefault("Workspace", {}).setdefault("$attributes", {})["DetailTest"] = "phone"
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("coastbuild: ready,", mode)
