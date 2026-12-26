#!/usr/bin/env python3
"""Turns a COPY of the repo into a measuring build: in-memory saves instead of the DataStores (so no
test can touch a real save) and tools/perf/lab/GpuLab.client.luau, which says what the picture costs
the graphics chip, place by place and effect by effect.

Run it from the checkout, on the copy:
  python3 tools/perf/labbuild.py /tmp/lab-copy && rojo build /tmp/lab-copy -o /tmp/lab-copy/lab.rbxl

Never run it on a checkout that will be committed or published."""
import json, pathlib, re, sys, tempfile

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
here = pathlib.Path(__file__).resolve().parents[2]
if root == here or not any(t in root.parents for t in map(lambda q: pathlib.Path(q).resolve(), ("/tmp", tempfile.gettempdir()))):
    sys.exit("labbuild: give it a throwaway copy under /tmp (or the temp folder), not the checkout itself")

FAKE = 'require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore"))'
swapped = 0
for f in (root / "src").rglob("*.luau"):
    s = f.read_text(encoding="utf-8")
    n = re.sub(r"""game:GetService\(\s*["']DataStoreService["']\s*\)""", "(" + FAKE + " :: any)", s)
    if n != s:
        swapped += 1
        f.write_bytes(n.encode("utf-8"))
left = [str(f) for f in (root / "src").rglob("*.luau") if re.search(r"""GetService\(\s*["'](DataStore|MemoryStore)Service|game\.DataStoreService""", f.read_text(encoding="utf-8"))]
print(f"FAKECHECK real={len(left)} fake={swapped}")
if left or swapped < 20:
    sys.exit("labbuild: some file still reaches the real stores, don't play this build: " + ", ".join(left))

p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaLab"
d["tree"]["ServerScriptService"]["LabFakeStore"] = {"$path": "tools/perf/lab/FakeStore.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["GpuLab"] = {"$path": "tools/perf/lab/GpuLab.client.luau"}
p.write_bytes(json.dumps(d, indent=2).encode("utf-8"))
