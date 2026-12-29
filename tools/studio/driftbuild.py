#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the drift look's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does) and tools/studio/drifttour's two scripts.

  python tools/studio/driftbuild.py <copy> [look | time]      (the copy must be under the temp folder; look: about
                                                        3 minutes of pictures, no frame timing;
                                                        time: the timing alone, 12 minutes)
  rojo build <copy> -o <copy>/drift.rbxl

Press Play and leave the window in front: it runs by itself for about 12 minutes and prints DRIFTEND.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
only = sys.argv.pop() if sys.argv[2:] in (["look"], ["time"]) else None
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "motionbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"driftbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# Midday, or midnight while the tour asks for it.
head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + '    do return if workspace:GetAttribute("DrNight") then 0.5 else 0 end\n')
# The tour holds the drift button.
swap("src/client/CarDrive.luau", "move.X, driftHeld() and not", "move.X, (driftHeld() or (_G :: any).DriftTour == true) and not")
# A new player's cards (the welcome, the tutorial, the Daily Spin) come up over the drive.
swap("src/client/Popups/FirstWelcome.luau", "function FirstWelcome.due(s: any): boolean\n", "function FirstWelcome.due(s: any): boolean\n\tif true then\n\t\treturn false\n\tend\n")
old = "\t\tself.store.useGame.getState().tick(self.now())\n\tend)\n\tself.opening = false\n"
swap("src/server/Towns.luau", old, "\t\tself.store.useGame.setState({ tutorial = Tutorial.DONE, level = 12 })\n" + old)
old = "function DailySpin.tryOpen(ctx: any)\n"
swap("src/client/Popups/DailySpin.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
if only:
    swap("tools/studio/drifttour.client.luau", f"local {only.upper()}_ONLY = false", f"local {only.upper()}_ONLY = true")
# What the timing leaves out: "all" (nothing of the drift's look is worked out or drawn), "smoke" or "marks".
old = "local function trail(key: string, cf: CFrame, slip: number, clear: boolean, rig: any, held: boolean?)\n"
swap("src/client/DriftFx.luau", old, old + "\tif (_G :: any).DriftOff == \"all\" then\n\t\treturn\n\tend\n")
old = "\t\t\te.Rate = thick * load * (if clear\n"
swap("src/client/DriftFx.luau", old, old.replace("thick", '(if (_G :: any).DriftOff == "smoke" then 0 else thick)'))
old = "\t\t\tif not line then\n\t\t\t\tlast[k] ="
swap("src/client/DriftFx.luau", old, '\t\t\tif (_G :: any).DriftOff == "marks" then\n\t\t\t\tline = nil\n' + old.replace("\tif not", "\telseif not"))
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD drift (Claude)"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("MotionTour")
d["tree"]["ServerScriptService"]["DriftTour"] = {"$path": "tools/studio/drifttour.server.luau"}
scripts["DriftTour"] = {"$path": "tools/studio/drifttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("driftbuild: ready")
