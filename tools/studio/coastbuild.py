#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Coast to Coast's Studio check: linezerobuild's in-memory
saves and tools/studio/coasttour's two scripts, which do it all by themselves after Play.

  python tools/studio/coastbuild.py <copy>      (the copy must be under the temp folder)
      about 12 minutes: the Race page, one race hopped along (every stage at speed and stood still, two
      pit stops, the finish, the win screen, the first Gold's card), the pits and the start arch, then
      the wet stages at a phone's detail with the race's rain and without
  python tools/studio/coastbuild.py <copy> weather     only the rain, snow and storm: about 5 minutes
  rojo build <copy> -o "<copy>/TEST BUILD coast (Claude).rbxl"

Read the COAST lines. Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
only = sys.argv.pop() if len(sys.argv) == 3 else None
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
# (And every other pop-up that queues: a new player's welcome gift, a level up... The race's own come up.)
old = "function Kit.push(ctx: any, key: string, rank: number, show: (done: () -> ()) -> (), when: (() -> boolean)?): boolean\n"
swap("src/client/Popups/Kit.luau", old, old + "\tif string.sub(key, 1, 5) ~= \"coast\" then\n\t\treturn false\n\tend\n")
swap("src/client/Hud.luau", "\tHud.open = ctx.open\n", "\tHud.open = ctx.open\n\t;(Hud :: any).ctx = ctx\n")
# (Gold whatever the time, so the prizes are handed over for real.)
old = "function CoastRace.medal(pi: number, secs: number): string?\n"
swap("src/shared/CoastRace.luau", old, old + "\tif secs < 3000 then\n\t\treturn \"gold\"\n\tend\n")
# (The race's own books, to hop along it; and the prize card's own way out.)
old = "local self: any = Server.new(opts.pool)\n"
swap("src/server/CoastRace.luau", old, old + "\t;(_G :: any).CtCoast = self\n")
old = "\toverlay = Kit.overlay(ctx, false, close)\n"
swap("src/client/Popups/Jackpot.luau", old, old + "\t;(_G :: any).CtCard = close\n")
if only:
    swap("tools/studio/coasttour.client.luau", "local ONLY = nil\n", f"local ONLY = {json.dumps(only)}\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD coast (Claude)"
tree = d["tree"]
tree["ServerScriptService"].pop("LineZeroTour")
tree["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
tree["ServerScriptService"]["CoastTour"] = {"$path": "tools/studio/coasttour.server.luau"}
tree["StarterPlayer"]["StarterPlayerScripts"]["CoastTour"] = {"$path": "tools/studio/coasttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("coastbuild: ready")
