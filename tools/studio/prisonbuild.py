#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Blackgull's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), the secret open, and tools/studio/prisontour's two scripts.

  python tools/studio/prisonbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/prison.rbxl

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
        sys.exit(f"prisonbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


if "\nBlackgull.OPEN = true" not in (root / "src/shared/Blackgull.luau").read_text(encoding="utf-8"):
    swap("src/shared/Blackgull.luau", "\nBlackgull.OPEN = false", "\nBlackgull.OPEN = true")
# The tide on demand (workspace's PrTide: seconds added to its clock), and the quest's record.
head = "function Blackgull.tide(now: number): (number, boolean, number)\n"
swap("src/shared/Blackgull.luau", head, head + '\tnow += (workspace :: any):GetAttribute("PrTide") or 0\n')
swap("src/server/Prison.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).PrServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaPrisonCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["PrisonTour"] = {"$path": "tools/studio/prisontour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["PrisonTour"] = {"$path": "tools/studio/prisontour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("prisonbuild: ready")
