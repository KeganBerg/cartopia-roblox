#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the animation pass's Studio check: in-memory saves instead of
the DataStores (as linezerobuild.py does) and tools/studio/motiontour's two scripts.

  python tools/studio/motionbuild.py <copy> [old TownLife.luau]    (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/motion.rbxl

Add --seats <Catalog.luau> to seat drivers from another Catalog's CABINS (this one's may be empty until
a publish's model build).

Add --friend for a stand-in second player who gets in and out of cars, watched from the one screen; it runs
by itself a minute after Play.

With an older TownLife.luau it also times how long a person takes to draw, old and new.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, re, runpy, shutil, sys

here = pathlib.Path(__file__).resolve().parent
seats = None
if "--seats" in sys.argv:
    i = sys.argv.index("--seats")
    seats = pathlib.Path(sys.argv[i + 1]).read_text(encoding="utf-8")
    del sys.argv[i : i + 2]
friend = "--friend" in sys.argv
if friend:
    sys.argv.remove("--friend")
if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
old = sys.argv.pop() if len(sys.argv) == 3 else None
runpy.run_path(str(here / "linezerobuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()
if old:
    shutil.copy(old, root / "src/client/TownLifeOld.luau")
if seats:
    block = re.compile(r"^Catalog\.CABINS = \{\n.*?^\}", re.S | re.M)
    found = block.search(seats).group(0).replace("V3(", "Vector3.new(")
    c = root / "src/shared/Models/Catalog.luau"
    c.write_text(block.sub(lambda _: found, c.read_text(encoding="utf-8"), count=1), encoding="utf-8")
    print("motionbuild:", found.count("hip ="), "seats")
# (Any car may be sat in, not only what a parked town car can be.)
g = root / "src/server/GetIn.luau"
t = g.read_text(encoding="utf-8")
assert "if not everyday(spec.model) then" in t
g.write_text(t.replace("if not everyday(spec.model) then", "if false then"), encoding="utf-8")
# (The car doors, before they're switched on for everyone.)
c = root / "src/client/CarDoor.luau"
c.write_text(c.read_text(encoding="utf-8").replace("CarDoor.ON = false", "CarDoor.ON = true"), encoding="utf-8")
assert "CarDoor.ON = true" in c.read_text(encoding="utf-8")
# (The flashing lights notice comes up over a new player's town.)
f = root / "src/client/Popups/FlashWarning.luau"
t = f.read_text(encoding="utf-8")
old = "if not Prefs.loaded or Prefs.get().flashHide then"
assert t.count(old) == 1, "FlashWarning has changed"
f.write_text(t.replace(old, "if true then"), encoding="utf-8")
if friend:
    o = root / "src/client/OtherCars.luau"
    t = o.read_text(encoding="utf-8")
    old = "for _, player in Players:GetPlayers() do"
    assert t.count(old) == 1, "OtherCars has changed"
    t = t.replace(old, "for _, player in standIn(Players:GetPlayers()) do")
    t = t.replace("local function step(dt: number)", """local fake: any = { UserId = -99, Name = "StandIn", Parent = Players }
local function standIn(list: { any }): { any }
	fake.Character = workspace:FindFirstChild("StandIn")
	if fake.Character then
		table.insert(list, fake)
	end
	return list
end

local function step(dt: number)""", 1)
    o.write_text(t, encoding="utf-8")
    m = root / "tools/studio/motiontour.server.luau"
    t = m.read_text(encoding="utf-8")
    assert t.count("local FRIEND = false") == 1
    m.write_text(t.replace("local FRIEND = false", "local FRIEND = true"), encoding="utf-8")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD cars (Claude)"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
d["tree"]["StarterPlayer"]["StarterPlayerScripts"].pop("LineZeroTour")
d["tree"]["ServerScriptService"]["MotionTour"] = {"$path": "tools/studio/motiontour.server.luau"}
d["tree"]["ReplicatedStorage"]["MotionSeats"] = {"$path": "tools/studio/motionseats.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["MotionTour"] = {"$path": "tools/studio/motiontour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("motionbuild: ready")
