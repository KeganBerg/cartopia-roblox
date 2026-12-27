#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the jungle temple's Studio check: in-memory saves instead of
the DataStores (as linezerobuild.py does) and tools/studio/serpenttour's two scripts.

  python tools/studio/serpentbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/serpent.rbxl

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
        sys.exit(f"serpentbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# What the tour needs to reach inside: the rooms' door, the saved rooms, the driver's hands.
swap("src/client/Serpent.luau", "\t\t-- The next room that's theirs to do.\n", "\t\t(_G :: any).StGo = go\n\t\t-- The next room that's theirs to do.\n")
swap("src/server/Serpent.luau", "\tlocal self = Server.new(opts :: any)\n", "\tlocal self = Server.new(opts :: any);\n\t(_G :: any).StLive = self\n")
swap(
    "src/client/CarDrive.luau",
    "\tif UserInputService:GetFocusedTextBox() then\n\t\tmove = Vector3.zero\n\tend\n\tif CarDrive.held then",
    "\tif (_G :: any).StMove then\n\t\tmove = (_G :: any).StMove(root) or move\n\tend\n\tif CarDrive.held then",
)
# The Basilisk's own model is only there after a publish: the Hellhound stands in for it.
c = root / "src/shared/Models/Catalog.luau"
s = c.read_text(encoding="utf-8")
if '"basilisk"' not in s and "basilisk =" not in s:
    end = s.rindex("return ")
    s = s[:end] + """for _, t in Catalog :: any do
	if type(t) == "table" and t.hellhound ~= nil and t.basilisk == nil then
		t.basilisk = t.hellhound
	end
end
""" + s[end:]
    c.write_text(s, encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaSerpentCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["SerpentTour"] = {"$path": "tools/studio/serpenttour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["SerpentTour"] = {"$path": "tools/studio/serpenttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("serpentbuild: ready")
