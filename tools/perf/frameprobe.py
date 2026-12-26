"""Names what runs in a join's long frames, for a Studio test build only (never commit its output).

    python3 tools/perf/frameprobe.py <copy of the repo>

Rewrites src/client in that copy so every task.wait/spawn/defer/delay, frame callback, remote and
DescendantAdded handler is timed under "Script:line", and adds src/first/FrameProbe.client.luau,
which prints each frame over 50 ms with the slowest of them. Server and shared code is untouched.
"""
import pathlib
import re
import shutil
import sys

root = pathlib.Path(sys.argv[1])
here = pathlib.Path(__file__).resolve().parent
assert root.resolve() != here.parent.parent, "give it a copy, not the working repo"
SIGNAL = re.compile(
    r"\b((?:RunService|runService)\.\w+|[\w.]+\.OnClientEvent|workspace\.Descendant\w+"
    r"|CollectionService:GetInstance\w+Signal\([^()]*\)):Connect\("
)
BIND = re.compile(r"\bRunService:BindToRenderStep\(")
TASK = re.compile(r"(?<![\w.])task\.(wait|spawn|defer|delay)\(")
for f in sorted((root / "src/client").rglob("*.luau")):
    out = []
    for n, line in enumerate(f.read_text(encoding="utf-8").split("\n"), 1):
        if not line.lstrip().startswith("--"):
            p = '_G.PT["%s:%d"]' % (f.name.split(".")[0], n)
            line = SIGNAL.sub(lambda m: "%s.on(%s, " % (p, m[1]), line)
            line = BIND.sub(p + ".bind(", line)
            line = TASK.sub(lambda m: "%s.%s(" % (p, m[1]), line)
        out.append(line)
    f.write_text("\n".join(out), encoding="utf-8", newline="\n")
shutil.copy(here / "FrameProbe.client.luau", root / "src/first/FrameProbe.client.luau")
