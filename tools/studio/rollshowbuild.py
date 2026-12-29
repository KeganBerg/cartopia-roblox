#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Lucky Roll celebration's Studio check: linezerobuild's
in-memory saves and tools/studio/rollshow's script, which plays the levels by itself and prints how
evenly the frames come.

  python tools/studio/rollshowbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/rollshow.rbxl

With --look it holds chosen moments still for pictures instead (tools/studio/rolllook).

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

look = "--look" in sys.argv
if look:
    sys.argv.remove("--look")
if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)


def edit(path, pairs):
    p = root / path
    s = p.read_text(encoding="utf-8")
    for a, b in pairs:
        if s.count(a) != 1:
            sys.exit(f"rollshowbuild: expected once in {path}, found {s.count(a)} times: {a!r}")
        s = s.replace(a, b)
    p.write_text(s, encoding="utf-8", newline="\n")


# Times the show's own work each frame.
edit("src/client/Popups/PackOpen.luau", [("\t\t\tset(t, true)\n", "\t\t\tlocal T0 = os.clock()\n\t\t\tset(t, true)\n\t\t\t_G.ShowWork = (_G.ShowWork or 0) + os.clock() - T0\n")])
if look:
    edit("src/client/Popups/PackOpen.luau", [("\t\t\tlocal t = os.clock() - t0\n", "\t\t\tlocal t = _G.RollHold or os.clock() - t0\n")])
# (One of its trials holds the place still.)
edit("src/client/RollWorld.luau", [("\t\tworkspace:BulkMoveTo(", "\t\tif not _G.RollStill then workspace:BulkMoveTo("), ("Enum.BulkMoveMode.FireCFrameChanged)", "Enum.BulkMoveMode.FireCFrameChanged) end")])
# A picture not uploaded yet: one of the same size stands in, so it costs the same to draw.
tex = root / "src/shared/AuraTextures.luau"
s = tex.read_text(encoding="utf-8")
ids = {l.strip().split(" = ")[0]: l.split("id = ")[1].split(",")[0].split(" ")[0] for l in s.splitlines() if "id = " in l and " = {" in l}
for key, other in {"garagewall": "minedrift", "garageroom": "labhall", "garagepanel": "slat", "garagedent": "spark", "garagebits": "shard", "garagecrack": "nebula", "garagetorn": "slat", "garagerails": "slat", "garagewreck": "slat", "garagespill": "minedrift", "garagemark": "spark", "garageright": "minedrift", "garagetall": "minedrift", "garagebulbs": "spark", "garagefan": "spark", "garageguard": "slat", "garagecage": "slat", "garagerays": "nebula"}.items():
    if ids[key] == "0":
        print(f"stand-in: {key} -> {other}")
        s = s.replace(f"\t{key} = {{ id = 0 ", f"\t{key} = {{ id = {ids[other]} ")
tex.write_text(s, encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaRollShowCheck"
d["tree"]["ServerScriptService"].pop("LineZeroTour")
scripts = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
scripts.pop("LineZeroTour")
scripts["RollShowRate"] = {"$path": "tools/studio/rolllook.client.luau" if look else "tools/studio/rollshow.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
