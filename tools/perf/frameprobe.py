"""Names what runs in a join's long frames, for a Studio test build only (never commit its output).

    python3 tools/perf/frameprobe.py <copy of the repo>

Rewrites src/client and the loading screen in that copy so every event handler, frame callback and
task.wait/spawn/defer/delay is timed under "Script:line", and adds src/first/FrameProbe.client.luau,
which prints each frame over 50 ms with the slowest of them. What a frame took beyond its scripts is
Roblox's own. Server and shared code is untouched.
"""
import pathlib
import re
import shutil
import sys

root = pathlib.Path(sys.argv[1])
here = pathlib.Path(__file__).resolve().parent
assert root.resolve() != here.parent.parent, "give it a copy, not the working repo"
CONNECT = re.compile(r":(Connect|Once)\((?!\s*(?:if\b|$))")
BIND = re.compile(r"\bRunService:BindToRenderStep\(")
TASK = re.compile(r"(?<![\w.])task\.(wait|spawn|defer|delay)\(")
FIRST = root / "src/first"
files = sorted((root / "src/client").rglob("*.luau")) + [FIRST / "Loading.client.luau", FIRST / "LoadingScreen.luau"]
for f in files:
    out = []
    for n, line in enumerate(f.read_text(encoding="utf-8").split("\n"), 1):
        if not line.lstrip().startswith("--"):
            p = '_G.PT["%s:%d"]' % (f.name.split(".")[0], n)
            # (PT % handler is the handler, timed: an operator needs no closing bracket.)
            line = CONNECT.sub(lambda m: ":%s(%s %% " % (m[1], p), line)
            line = BIND.sub(p + ".bind(", line)
            line = TASK.sub(lambda m: "%s.%s(" % (p, m[1]), line)
        out.append(line)
    text = "\n".join(out)
    if f.name == "Loading.client.luau":
        text = 'require(script.Parent:WaitForChild("FrameProbeLib"))\n' + text
    f.write_text(text, encoding="utf-8", newline="\n")
shutil.copy(here / "FrameProbe.client.luau", FIRST / "FrameProbe.client.luau")
shutil.copy(here / "FrameProbeLib.luau", FIRST / "FrameProbeLib.luau")
