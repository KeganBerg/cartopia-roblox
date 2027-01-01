#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Lava Run's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), a clock that can be set to any hour of the mountain's week, and
tools/studio/lavatour's two scripts, which run it all by themselves.

  python tools/studio/lavabuild.py <copy>     (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD lava (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new, times=1):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) < 1 or (times and s.count(old) != times):
        sys.exit(f"lavabuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


NOW = "workspace:GetServerTimeNow()"
for file in ("src/client/Eruption.luau", "src/server/Eruption.luau", "src/server/IslandRaces.luau", "src/client/EmberLamp.luau"):
    swap(file, NOW, f"({NOW} + ((workspace:GetAttribute(\"LavaShift\") :: number?) or 0))", 0)
old = "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))"
swap("src/server/init.server.luau", old, old + "\n;(_G :: any).LvTowns = towns")
swap("src/server/init.server.luau", "local okL, lava = pcall((require(script.Eruption) :: any).start, remotes, lavaOpts)", "local okL, lava = pcall((require(script.Eruption) :: any).start, remotes, lavaOpts)\n\t\t\t;(_G :: any).LvServer = lava\n\t\t\t;(_G :: any).LvPlace = lavaOpts.place")
swap("src/client/CarDrive.luau", "local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero", "local move: Vector3 = (_G :: any).LvMove or (if controls then controls:GetMoveVector() else Vector3.zero)")
# The hidden forge, played after the run (tools/studio/forgetour): its pour's button held by the script.
if "Forge.OPEN = true" in (root / "src/shared/Forge.luau").read_text(encoding="utf-8"):
    old = "\tWorks._panel = panel"
    swap("src/client/ForgeWorks.luau", old, "\t;(_G :: any).FgPress = press\n" + old)
    old = "\t\tif okE and forge then\n"
    swap("src/server/init.server.luau", old, old + "\t\t\tlocal kit = _G :: any\n\t\t\tkit.FgServer = forge\n\t\t\tkit.FgWalk = function(player: Player)\n\t\t\t\tDrive.set(player, false)\n\t\t\tend\n")
# (The checks take a card down by hand: the queue's told, or none comes after it.)
f = root / "src/client/Popups/Kit.luau"
k = f.read_text(encoding="utf-8").rstrip()
if not k.endswith("return Kit"):
    sys.exit("lavabuild: Kit.luau has changed")
f.write_text(k[: -len("return Kit")] + ";(_G :: any).KitSkip = function()\n\tshowing = nil\n\ttask.defer(pump)\nend\n\nreturn Kit\n", encoding="utf-8", newline="\n")
# (Daily Rewards, the Daily Spin, the flashing lights notice and the bought card would come up over it all.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
    "Bought": "function Bought.start(ctx: any)\n",
}.items():
    swap(f"src/client/Popups/{name}.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD lava (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["LavaTour"] = {"$path": "tools/studio/lavatour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["LavaTour"] = {"$path": "tools/studio/lavatour.client.luau"}
d["tree"]["ServerScriptService"]["ForgeTour"] = {"$path": "tools/studio/forgetour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["ForgeTour"] = {"$path": "tools/studio/forgetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("lavabuild: ready")
