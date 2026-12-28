#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the street furniture's Studio check: the police chases'
build (in-memory saves, a way to stand the player anywhere in a car) with tools/studio/knocktour's script.

  python tools/studio/knockbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/knock.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "chasebuild.py"), run_name="__main__")  # stops here if a store is left
p = pathlib.Path(sys.argv[1]).resolve() / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaKnockCheck"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["KnockTour"] = {"$path": "tools/studio/knocktour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("knockbuild: ready")
