#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the buttons' Studio check: linezerobuild's in-memory saves
and tools/studio/buttonrate's script. Build it from two commits to compare them.

  python tools/studio/buttonratebuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/buttonrate.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, shutil, subprocess, sys

if len(sys.argv) != 2:
    sys.exit(__doc__)
root, here = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(__file__).resolve().parent
if subprocess.run([sys.executable, str(here / "linezerobuild.py"), str(root)]).returncode:
    sys.exit(1)
shutil.copy(here / "buttonrate.client.luau", root / "buttonrate.client.luau")
# The check opens the starter gift itself, so it needs the HUD's context.
p = root / "src/client/Popups/FirstWelcome.luau"
a = "function FirstWelcome.start(ctx: any)\n"
text = p.read_text(encoding="utf-8")
if text.count(a) != 1:
    sys.exit("buttonratebuild: FirstWelcome.start has changed")
p.write_text(text.replace(a, a + "\t(_G :: any).BrCtx = ctx\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaButtonRate"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["ButtonRate"] = {"$path": "buttonrate.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
