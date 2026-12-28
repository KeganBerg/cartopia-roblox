#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the animation pass's Studio check: in-memory saves instead of
the DataStores (as linezerobuild.py does) and tools/studio/motiontour's two scripts.

  python tools/studio/motionbuild.py <copy> [old TownLife.luau]    (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/motion.rbxl

With an older TownLife.luau it also times how long a person takes to draw, old and new.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
old = sys.argv.pop() if len(sys.argv) == 3 else None
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
if old:
    shutil.copy(old, root / "src/client/TownLifeOld.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaMotionCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MotionTour"] = {"$path": "tools/studio/motiontour.server.luau"}
d["tree"]["ReplicatedStorage"]["MotionSeats"] = {"$path": "tools/studio/motionseats.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MotionTour"] = {"$path": "tools/studio/motiontour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("motionbuild: ready")
