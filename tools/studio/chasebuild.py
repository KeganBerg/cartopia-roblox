#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the police chases' Studio check: in-memory saves instead of
the DataStores (as linezerobuild.py does) and tools/studio/chasetour's two scripts.

  python tools/studio/chasebuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/chase.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
# (A new player's town: chases allowed before its tutorial's done.)
f = root / "src/client/Police.luau"
s = f.read_text(encoding="utf-8")
old = "if ok and s and (s.tutorial or 99) < 99 then"
if s.count(old) != 1:
    sys.exit("chasebuild: client/Police has changed, look for: " + old)
f.write_text(s.replace(old, "if false then"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaChaseCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["ChaseTour"] = {"$path": "tools/studio/chasetour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["ChaseTour"] = {"$path": "tools/studio/chasetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("chasebuild: ready")
