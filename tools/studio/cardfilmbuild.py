#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the prize films' Studio check: linezerobuild's in-memory
saves and tools/studio/cardfilm's script.

  python tools/studio/cardfilmbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/cardfilm.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaCardFilm"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CardFilmCheck"] = {"$path": "tools/studio/cardfilm.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
