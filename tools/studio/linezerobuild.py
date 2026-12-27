#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Citywide Mystery's Studio check: in-memory saves instead
of the DataStores (no test can touch a real save) and tools/studio/linezerotour's two scripts.

  python tools/studio/linezerobuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/linezero.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, re, sys, tempfile

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
here = pathlib.Path(__file__).resolve().parents[2]
if pathlib.Path(tempfile.gettempdir()).resolve() not in root.parents:
    sys.exit("linezerobuild: give it a throwaway copy under the temp folder, not a checkout")

FAKE = 'require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore"))'
swapped = 0
for f in (root / "src").rglob("*.luau"):
    s = f.read_text(encoding="utf-8")
    n = re.sub(r"""game:GetService\(\s*["']DataStoreService["']\s*\)""", "(" + FAKE + " :: any)", s)
    if n != s:
        swapped += 1
        f.write_text(n, encoding="utf-8", newline="\n")
left = [
    str(f)
    for f in (root / "src").rglob("*.luau")
    if re.search(r"""GetService\(\s*["'](DataStore|MemoryStore)Service|game\.DataStoreService""", f.read_text(encoding="utf-8"))
]
print(f"FAKECHECK real={len(left)} fake={swapped}")
if left or swapped < 20:
    sys.exit("linezerobuild: some file still reaches the real stores, don't play this build: " + ", ".join(left))

p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaLineZeroCheck"
d["tree"]["ServerScriptService"]["LabFakeStore"] = {"$path": "tools/perf/lab/FakeStore.luau"}
d["tree"]["ServerScriptService"]["LineZeroTour"] = {"$path": "tools/studio/linezerotour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["LineZeroTour"] = {"$path": "tools/studio/linezerotour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
