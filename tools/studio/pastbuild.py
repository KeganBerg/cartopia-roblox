#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into Velora 1955's Studio check: in-memory saves instead of the
DataStores (as linezerobuild.py does), the way in open, and tools/studio/pasttour's two scripts.

  python tools/studio/pastbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/past.rbxl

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
        sys.exit(f"pastbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


s = (root / "src/shared/Past.luau").read_text(encoding="utf-8")
if "\nPast.OPEN = true" not in s:
    swap("src/shared/Past.luau", "\nPast.OPEN = false", "\nPast.OPEN = true")
# What the tour needs to reach inside: the way through, and the clues they've found.
swap("src/server/Past.luau", '\tlocal event = Instance.new("RemoteEvent")\n', '\t;(_G :: any).P55Trip = self\n\tlocal event = Instance.new("RemoteEvent")\n')
swap("src/server/PastCase.luau", '\tlocal RunService = game:GetService("RunService")\n', '\t;(_G :: any).P55Case = { opts = opts, lend = lend }\n\tlocal RunService = game:GetService("RunService")\n')
swap("src/client/Past.luau", "local function arrived()\n", ";(_G :: any).P55Go = go\nlocal function arrived()\n")
# The Tomorrow's own model is only there after a publish: until then the Stratos stands in for it.
c = root / "src/shared/Models/Catalog.luau"
s = c.read_text(encoding="utf-8")
stand = "\ttomorrow =" not in s and '"tomorrow"' not in s
if stand:
    end = s.rindex("return ")
    s = s[:end] + """for _, t in Catalog :: any do
	if type(t) == "table" and t.stratos ~= nil and t.tomorrow == nil then
		t.tomorrow = t.stratos
	end
end
""" + s[end:]
    c.write_text(s, encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaPastCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["PastTour"] = {"$path": "tools/studio/pasttour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["PastTour"] = {"$path": "tools/studio/pasttour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("pastbuild: ready" + (" (the Stratos stands in for The Tomorrow)" if stand else ""))
