#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the saves check: in-memory saves instead of the DataStores
(as linezerobuild.py does), an old Saves.luau beside the new one, and tools/studio/savestest.

  python tools/studio/savesbuild.py <copy> <old Saves.luau> [quick]      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/saves.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
quick = sys.argv[-1] == "quick" and sys.argv.pop() == "quick"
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
    # (In Studio a failed load opens a town that is never saved. Here it kicks, as in the live game.)
    ('if RunService:IsStudio() and failure.reason ~= "locked" then', "if false then"),
    ("local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n", "local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))\n;(_G :: any).SaveLab = { saves = saves, towns = towns, Saves = Saves }\n"),
]:
    if s.count(a) != 1:
        sys.exit(f"savesbuild: init.server has changed, look for: {a}")
    s = s.replace(a, b)
f.write_text(s, encoding="utf-8", newline="\n")
# (The flashing lights notice comes up over a new player's town.)
f = root / "src/client/Popups/FlashWarning.luau"
s = f.read_text(encoding="utf-8")
a = "local function queue(ctx: any)\n"
if s.count(a) != 1:
    sys.exit("savesbuild: Popups/FlashWarning has changed, look for: " + a)
f.write_text(s.replace(a, a + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
if quick:
    f = root / "tools/studio/savestest.server.luau"
    s = f.read_text(encoding="utf-8")
    if s.count("local QUICK = false") != 1:
        sys.exit("savesbuild: savestest has changed, look for: local QUICK = false")
    f.write_text(s.replace("local QUICK = false", "local QUICK = true"), encoding="utf-8", newline="\n")
shutil.copy(old, root / "tools/studio/OldSaves.luau")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD saves (Claude)"
sss = d["tree"]["ServerScriptService"]
sss.pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
sss["LabFakeStoreBase"] = {"$path": "tools/perf/lab/FakeStore.luau"}
sss["LabFakeStore"] = {"$path": "tools/studio/savelabstore.luau"}
sss["OldSaves"] = {"$path": "tools/studio/OldSaves.luau"}
sss["SavesTest"] = {"$path": "tools/studio/savestest.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["SavesTest"] = {"$path": "tools/studio/savestest.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("savesbuild: ready")
