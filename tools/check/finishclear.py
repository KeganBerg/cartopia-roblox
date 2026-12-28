#!/usr/bin/env python3
"""Where a car can stop past each drag strip's finish line with no lamp, palm or pole of the drawn
scenery between it and the finish camera (shared/FinishFilm CLEAR). Prints the table to paste there.

  python3 tools/check/finishclear.py [build/meshes.json]     (from the model build; needs numpy)

It draws the last shot (FinishFilm.camera, a phone's wide picture, the car off to the left) for a stop
at every 5 studs and counts how much of the picture anything at the kerb by the lens covers."""
import json, pathlib, re, sys
import numpy as np

root = pathlib.Path(__file__).resolve().parents[2]
meshes = json.load(open(sys.argv[1] if len(sys.argv) > 1 else root / "build/meshes.json"))
BOX = np.array([[i, j, k] for i in (-.5, .5) for j in (-.5, .5) for k in (-.5, .5)])
BOX_FACES = np.array([[0, 1, 3], [0, 3, 2], [4, 5, 7], [4, 7, 6], [0, 1, 5], [0, 5, 4], [2, 3, 7], [2, 7, 6]])
STEP, FROM, TO, NEARER = 5, 40, 345, 34
# Where the last shot stands from the car as it arrives, settles and drifts, and its turn to the right
# that sets the car in the left of the picture.
CAMERAS, TURN = np.array([[9.4, 6.8, 33], [10.2, 6.4, 38], [9.1, 6.7, 36.8], [8, 7, 35.6]]), np.radians(15)
TALL, WIDE = np.tan(np.radians(23)), 1.9


def turned(x, y, z, w):
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


strips, name = {}, None
for line in open(root / "src/shared/Models/RaceScenery.luau"):
    if m := re.match(r'\s*\["([^"]+)"\] = \{', line):
        name = m[1] if m[1].startswith("race:") and not m[1].endswith(":far") else None
        continue
    m = re.match(r'\s*\{ "\w+", (.*) \},', line)
    if not (m and name):
        continue
    n = [float(x) for x in m[1].split(", ")[:10]]
    length = 2000 if name.endswith(":half") else 4000 if name.endswith(":mile") else 1000
    if h := re.search(r'"([0-9a-f]{16})"', line):
        g = meshes.get(h[1])
        if not g:
            continue
        p = np.array(g["pos"]).reshape(-1, 3)
        lo, hi = p.min(0), p.max(0)
        p = (p - (lo + hi) / 2) / np.maximum(hi - lo, 1e-9)
        faces = np.array(g["idx"]).reshape(-1, 3)
    else:
        p, faces = BOX, BOX_FACES
    t = ((p * n[7:10]) @ turned(*n[3:7]).T + n[:3])[faces]
    near, far = t[:, :, 2].min(1), t[:, :, 2].max(1)
    t = t[(far > length - 5) & (near < length + 460) & (far - near < 60)]
    if len(t):
        strips.setdefault((name, length), []).append(t)

print("FinishFilm.CLEAR = {")
s = np.linspace(0, 1, 15)
for (name, length), found in sorted(strips.items()):
    t = np.concatenate(found)
    p = np.concatenate([t[:, a, None] * (1 - s)[None, :, None] + t[:, b, None] * s[None, :, None] for a, b in ((0, 1), (1, 2), (2, 0))]).reshape(-1, 3)
    # (What stands tall at the kerb, by the lens: shops and stacks further back are the view.)
    p = p[(p[:, 1] > 5) & (abs(p[:, 0]) < 22)]
    covered = []
    for stop in range(FROM, TO + 1, STEP):
        car = np.array([5, 3, length + stop])
        worst = 0
        for camera in CAMERAS:
            eye = car + camera
            f = -camera / np.linalg.norm(camera)
            f = np.array([f[0] * np.cos(TURN) - f[2] * np.sin(TURN), f[1], f[0] * np.sin(TURN) + f[2] * np.cos(TURN)])
            right = np.cross(f, [0, 1, 0])
            right /= np.linalg.norm(right)
            q = p - eye
            d = q @ f
            q, d = q[(d > .5) & (d < NEARER)], d[(d > .5) & (d < NEARER)]
            x, y = q @ right / d / TALL / WIDE, q @ np.cross(right, f) / d / TALL
            k = (abs(x) < 1) & (y < 1) & (y > -.8)
            worst = max(worst, len(set(zip((x[k] * 20).astype(int), (y[k] * 12).astype(int)))))
        covered.append((stop, worst))
    ranges = []
    for stop, c in covered:
        if c <= 6:
            if ranges and ranges[-1][1] == stop - STEP:
                ranges[-1][1] = stop
            else:
                ranges.append([stop, stop])
    print(f'\t["{name[5:]}"] = {{ ' + ", ".join(f"{{ {a}, {b} }}" for a, b in ranges) + " },")
print("}")
