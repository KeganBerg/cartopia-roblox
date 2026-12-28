#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Race menu films' Studio check: linezerobuild's
in-memory saves and tools/studio/racefilm's script, with the flashing lights warning passed by.

  python tools/studio/racefilmbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/racefilm.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)
p = root / "src/client/Popups/FlashWarning.luau"
s = p.read_text(encoding="utf-8")
head = "function FlashWarning.show(gui: Instance, done: (() -> ())?): Instance\n"
if s.count(head) != 1:
    sys.exit("racefilmbuild: FlashWarning.show has changed")
p.write_text(s.replace(head, head + "\tif true then\n\t\tif done then\n\t\t\tdone()\n\t\tend\n\t\treturn Instance.new(\"Folder\")\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaRaceFilm"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["RaceFilmCheck"] = {"$path": "tools/studio/racefilm.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
