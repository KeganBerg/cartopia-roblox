#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the cars' Studio look: motionbuild.py's in-memory saves,
with tools/studio/carlook.client.luau doing the showing.

  python tools/studio/carlookbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/carlook.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "motionbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
# (So an older copy of the game, for comparing, can be looked at the same way.)
shutil.copy(here / "carlook.client.luau", root / "tools/studio/carlook.client.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaCarLook"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("MotionTour")
scripts["CarLook"] = {"$path": "tools/studio/carlook.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("carlookbuild: ready")
