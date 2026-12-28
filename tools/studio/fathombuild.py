#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Fathom's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), the secret open, and tools/studio/fathomtour's two scripts.

  python tools/studio/fathombuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/fathom.rbxl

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
        sys.exit(f"fathombuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


if "\nFathom.OPEN = true" not in (root / "src/shared/Fathom.luau").read_text(encoding="utf-8"):
    swap("src/shared/Fathom.luau", "\nFathom.OPEN = false", "\nFathom.OPEN = true")
# What the tour needs to reach inside: the side quests' record, and this player's own game.
swap("src/server/Fathom.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).FtServer = self\n\tlocal event = Instance.new("RemoteEvent")\n')
swap("src/client/Fathom.luau", "\tevent = e\n", "\tevent = e\n\t;(_G :: any).FtClient = { client = FathomClient, drive = CarDrive }\n")
# (And its own hands on the wheel: FtDrive.)
swap("src/client/CarDrive.luau", "\tif UserInputService:GetFocusedTextBox() then\n\t\tmove = Vector3.zero\n", "\tmove = (_G :: any).FtMove or move\n\tif UserInputService:GetFocusedTextBox() then\n\t\tmove = Vector3.zero\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaFathomCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["FathomTour"] = {"$path": "tools/studio/fathomtour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["FathomTour"] = {"$path": "tools/studio/fathomtour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("fathombuild: ready")
