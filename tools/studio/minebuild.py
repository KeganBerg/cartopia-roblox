#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Canary Deep's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), the secret open, and tools/studio/minetour's two scripts.

  python tools/studio/minebuild.py <copy> [quick]     (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD mine (Claude).rbxl"

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
quick = "quick" in sys.argv[2:]
sys.argv = sys.argv[:2]
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"minebuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


if "\nMine.OPEN = true" not in (root / "src/shared/Mine.luau").read_text(encoding="utf-8"):
    swap("src/shared/Mine.luau", "\nMine.OPEN = false", "\nMine.OPEN = true")
# (The quest's record, for the tour.)
swap("src/server/Mine.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).MnServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
swap("src/server/init.server.luau", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n;(_G :: any).MnTowns = towns")
# (And the homes, to hang the ride photo and the gold canary in one.)
swap("src/server/init.server.luau", "\nhomes:start()\n", "\nhomes:start()\n;(_G :: any).HmServer = homes\n")
# (Daily Rewards, the Daily Spin and the flashing lights notice would come up over it all.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
}.items():
    swap(f"src/client/Popups/{name}.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
# (The tour presses the cards' own buttons: what each does is kept where it can call it.)
swap("src/client/Popups/Kit.luau", "function Kit.buttons(parent: Instance, y: number, list: { { text: string, kind: string?, go: () -> () } }, h: number?)\n", "function Kit.buttons(parent: Instance, y: number, list: { { text: string, kind: string?, go: () -> () } }, h: number?)\n\trawset(_G :: any, 'MnButtons', list)\n")
swap("src/client/Popups/Jackpot.luau", "\toverlay = Kit.overlay(ctx, false, close)\n", "\toverlay = Kit.overlay(ctx, false, close)\n\t;(_G :: any).MnShut = close\n")
swap("src/client/Popups/SecretPrize.luau", "\tlocal claim = Ui.buy(", "\t;(_G :: any).MnShut = close\n\tlocal claim = Ui.buy(")
if quick:
    swap("tools/studio/minetour.server.luau", "local QUICK = false", "local QUICK = true")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD mine (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MineTour"] = {"$path": "tools/studio/minetour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MineTour"] = {"$path": "tools/studio/minetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("minebuild: ready")
