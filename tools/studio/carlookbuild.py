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
mine, copy = here / "carlook.client.luau", root / "tools/studio/carlook.client.luau"
if mine != copy:
    shutil.copy(mine, copy)
# (No flashing lights notice over the picture.)
f = root / "src/client/Popups/FlashWarning.luau"
s = f.read_text(encoding="utf-8")
head = "function FlashWarning.start(ctx: any)\n"
if s.count(head) != 1:
    sys.exit("carlookbuild: FlashWarning has changed")
f.write_text(s.replace(head, head + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD cars (Claude)"
# (Phone detail from the first frame, for the street.)
d["tree"]["Workspace"].setdefault("$attributes", {})["DetailTest"] = "phone"
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("MotionTour")
scripts["CarLook"] = {"$path": "tools/studio/carlook.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("carlookbuild: ready")
