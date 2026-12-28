#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Canary Deep's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), the secret open, and tools/studio/minetour's two scripts.

  python tools/studio/minebuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/mine.rbxl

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
        sys.exit(f"minebuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


if "\nMine.OPEN = true" not in (root / "src/shared/Mine.luau").read_text(encoding="utf-8"):
    swap("src/shared/Mine.luau", "\nMine.OPEN = false", "\nMine.OPEN = true")
# (The quest's record, for the tour.)
swap("src/server/Mine.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).MnServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
# (And the homes, to hang the ride photo and the gold canary in one.)
swap("src/server/init.server.luau", "\nhomes:start()\n", "\nhomes:start()\n;(_G :: any).HmServer = homes\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaMineCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MineTour"] = {"$path": "tools/studio/minetour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MineTour"] = {"$path": "tools/studio/minetour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("minebuild: ready")
