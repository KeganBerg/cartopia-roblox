#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Velora buildings' Studio check (shared/Facades,
client/Horizon): in-memory saves (landmarkbuild.py), the hour held by the tour, and
tools/studio/veloratour's script.

  python tools/studio/velorabuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o "<copy>/TEST BUILD velora (Claude).rbxl"

It runs by itself after Play (about 11 minutes). It prints FAKECHECK: play the place only when it says
real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "landmarkbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
f = root / "src/shared/Game/clock.luau"
s = f.read_text(encoding="utf-8")
head = "function ____exports.dayPhase(now)\n"
if s.count(head) != 1:
    sys.exit(f"velorabuild: clock.luau has changed, look for: {head}")
f.write_text(s.replace(head, head + '    local held = (workspace :: any):GetAttribute("SeaPhase")\n    if held then\n        return held\n    end\n'), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD velora (Claude)"
d["tree"]["ServerScriptService"].pop("LandmarkTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LandmarkTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["VeloraTour"] = {"$path": "tools/studio/veloratour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("velorabuild: ready")
