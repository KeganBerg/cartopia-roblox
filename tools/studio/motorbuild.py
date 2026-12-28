#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Motor Museum night's Studio check: in-memory saves
instead of the DataStores (as linezerobuild.py does), the night open, and tools/studio/motortour's two
scripts.

  python tools/studio/motorbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/motor.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"motorbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


if "\nMotorMuseum.NIGHT_OPEN = true" not in (root / "src/shared/MotorMuseum.luau").read_text(encoding="utf-8"):
    swap("src/shared/MotorMuseum.luau", "\nMotorMuseum.NIGHT_OPEN = false", "\nMotorMuseum.NIGHT_OPEN = true")
# (The night's record, for the tour.)
swap("src/server/MotorNight.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).MtServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
# The hour on demand: workspace's MtPhase holds it (0.28 is just before dusk, 0.5 midnight, 0 noon).
held = '    local held = (workspace :: any):GetAttribute("MtPhase")\n'
head = "function ____exports.dayPhase(now)\n"
swap("src/shared/Game/clock.luau", head, head + held + "    if held then\n        return held\n    end\n")
head = "function ____exports.msUntilNight(now)\n"
swap("src/shared/Game/clock.luau", head, head + held + "    if held then\n        return if ____exports.isNight(now) then 0 else ((____exports.OPEN_FROM - held) % 1) * ____exports.DAY_MS\n    end\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaMotorCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MotorTour"] = {"$path": "tools/studio/motortour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MotorTour"] = {"$path": "tools/studio/motortour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("motorbuild: ready")
