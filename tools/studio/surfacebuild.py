#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the surfaces' Studio check: Velora 1955's own check
(pastbuild.py: in-memory saves, PtIn, PtCam...), the game's surfaces switched on, and
tools/studio/surfacetour's script to compare them with the stock materials.

  python tools/studio/surfacebuild.py <copy>      (the copy must be under the temp folder)
  (add `cloth` for the cloth everywhere in the game: clothtour.client.luau, about 4 minutes)
  rojo build <copy> -o "<copy>/TEST BUILD surfaces (Claude).rbxl"

Open it, run build/surfaces/lookup.luau in edit mode (it puts the pictures on), then Play: it goes
round by itself (about 9 minutes), printing SURFSHOT <name> as each view stands still for a picture.
It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
cloth = sys.argv[2:] == ["cloth"]
if len(sys.argv) != 2 and not cloth:
    sys.exit(__doc__)
sys.argv = sys.argv[:2]
runpy.run_path(str(here / "pastbuild.py"), run_name="__main__")
root = pathlib.Path(sys.argv[1]).resolve()
f = root / "src/shared/SurfaceSet.luau"
s = f.read_text(encoding="utf-8")
if s.count("\tready = ") != 1:
    sys.exit("surfacebuild: SurfaceSet has changed")
f.write_text(s.replace("ready = false", "ready = true"), encoding="utf-8", newline="\n")
# (The flashing lights notice and the Daily Spin come up over the view.)
for name, old in {
    "FlashWarning": "local function queue(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
}.items():
    f = root / f"src/client/Popups/{name}.luau"
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"surfacebuild: Popups/{name} has changed, look for: {old}")
    f.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "TEST BUILD surfaces (Claude)"
d["tree"]["ServerScriptService"]["SurfaceTour"] = {"$path": "tools/studio/surfacetour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["SurfaceTour"] = {"$path": f"tools/studio/{'clothtour' if cloth else 'surfacetour'}.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("surfacebuild: ready")
