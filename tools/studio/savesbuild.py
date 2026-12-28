#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the saves check: in-memory saves instead of the DataStores
(as linezerobuild.py does), an old Saves.luau beside the new one, and tools/studio/savestest.

  python tools/studio/savesbuild.py <copy> <old Saves.luau>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/saves.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 3:
    sys.exit(__doc__)
old = pathlib.Path(sys.argv.pop()).resolve()
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
f = root / "src/server/init.server.luau"
s = f.read_text(encoding="utf-8")
for a, b in [
    # A Studio test never takes a lock over, so this one plays the part of a live server.
    ("job = if RunService:IsStudio() then Saves.STUDIO_JOB else game.JobId,", 'job = "new-server",'),
    ("local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n;(_G :: any).SaveLab = { saves = saves, towns = towns, Saves = Saves }\n"),
]:
    if s.count(a) != 1:
        sys.exit(f"savesbuild: init.server has changed, look for: {a}")
    s = s.replace(a, b)
f.write_text(s, encoding="utf-8", newline="\n")
shutil.copy(old, root / "tools/studio/OldSaves.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaSavesCheck"
sss = d["tree"]["ServerScriptService"]
sss.pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
sss["LabFakeStoreBase"] = {"$path": "tools/perf/lab/FakeStore.luau"}
sss["LabFakeStore"] = {"$path": "tools/studio/savelabstore.luau"}
sss["OldSaves"] = {"$path": "tools/studio/OldSaves.luau"}
sss["SavesTest"] = {"$path": "tools/studio/savestest.server.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("savesbuild: ready")
