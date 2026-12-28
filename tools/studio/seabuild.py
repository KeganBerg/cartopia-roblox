#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the sea's Studio check (Mango Key's flicker and horizon, and
the ferry's road signs): in-memory saves instead of the DataStores (as linezerobuild.py does), the
hour on demand, and tools/studio/seatour's scripts.

  python tools/studio/seabuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/sea.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()

# The hour on demand: workspace's SeaPhase holds it (0.5 midnight, 0 noon).
f = root / "src/shared/Game/clock.luau"
s = f.read_text(encoding="utf-8")
head = "function ____exports.dayPhase(now)\n"
if s.count(head) != 1:
    sys.exit(f"seabuild: clock.luau has changed, look for: {head}")
held = '    local held = (workspace :: any):GetAttribute("SeaPhase")\n    if held then\n        return held\n    end\n'
f.write_text(s.replace(head, head + held), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaSeaCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["SeaTour"] = {"$path": "tools/studio/seatour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["SeaTour"] = {"$path": "tools/studio/seatour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("seabuild: ready")
