#!/usr/bin/env python3
"""Turns a COPY of the repo into a measuring build: in-memory saves instead of the DataStores (so no
test can touch a real save) and tools/perf/lab/GpuLab.client.luau, which says what the picture costs
the graphics chip, place by place and effect by effect.

Run it from the checkout, on the copy:
  python3 tools/perf/labbuild.py /tmp/lab-copy && rojo build /tmp/lab-copy -o /tmp/lab-copy/lab.rbxl

Add `soak` after the copy's path for tools/perf/lab/SoakLab.client.luau instead: does the game slow down
the longer it runs?

Never run it on a checkout that will be committed or published."""
import json, pathlib, re, sys

if len(sys.argv) not in (2, 3) or sys.argv[2:] not in ([], ["soak"]):
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
here = pathlib.Path(__file__).resolve().parents[2]
if root == here or not str(root).startswith(("/tmp/", "/private/tmp/")):
    sys.exit("labbuild: give it a throwaway copy under /tmp, not the checkout itself")

FAKE = 'require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore"))'
swapped = 0
for f in (root / "src").rglob("*.luau"):
    s = f.read_text()
    n = re.sub(r"""game:GetService\(\s*["']DataStoreService["']\s*\)""", "(" + FAKE + " :: any)", s)
    if n != s:
        swapped += 1
        f.write_text(n)
left = [str(f) for f in (root / "src").rglob("*.luau") if re.search(r"""GetService\(\s*["'](DataStore|MemoryStore)Service|game\.DataStoreService""", f.read_text())]
print(f"FAKECHECK real={len(left)} fake={swapped}")
if left or swapped < 20:
    sys.exit("labbuild: some file still reaches the real stores, don't play this build: " + ", ".join(left))

if sys.argv[2:]:
    # (Velora counts as found, for the real warp there.)
    f = root / "src/server/Prefs.luau"
    s = f.read_text()
    n = re.sub(r"return p ~= nil and table\.find\(p\.found, id\) ~= nil", "return p ~= nil", s)
    if n == s:
        sys.exit("labbuild: Prefs.hasFound has changed")
    f.write_text(n)
    # (The flashing lights warning waits for a tap, and holds a new player's tutorial back with it.)
    f = root / "src/client/Popups/FlashWarning.luau"
    s = f.read_text()
    n = s.replace("if not Prefs.loaded or Prefs.get().flashHide then", "if true then")
    if n == s:
        sys.exit("labbuild: FlashWarning.start has changed, see to the line that skips it")
    f.write_text(n)

p = root / "default.project.json"
d = json.loads(p.read_text())
d["name"] = "CartopiaLab"
d["tree"]["ServerScriptService"]["LabFakeStore"] = {"$path": "tools/perf/lab/FakeStore.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["PerfLab"] = {"$path": f"tools/perf/lab/{'SoakLab' if sys.argv[2:] else 'GpuLab'}.client.luau"}
p.write_text(json.dumps(d, indent=2))
