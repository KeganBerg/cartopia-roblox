# The Jailbird Stripes wrap's Roblox tiles (skin 47, tools/jobskins/apply.mjs; Blackgull Prison's
# prize for all 15 of Ferris Vane's stashes): an inmate's shirt as paint, broad black and cream bands
# brushed on by hand, with tally marks and gulls scratched into the black (no letters or numbers: the
# tile runs mirrored on some of a car's faces), and a watchtower's searchlight sliding over it at 4
# moments for client/SkinMotion, plus the picker swatch.
#   python3 tools/models/skins-roblox/jailbird.py   (writes tools/models/skins/skin47-*.png; run it
#   again after tools/models/skins.mjs, which bakes skin 47 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
TAU = 2 * np.pi
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S

def noise(cx, cy, seed):
    # Smooth noise that repeats every tile, 0..1.
    g = np.random.default_rng(seed).random((cy, cx)).astype(np.float32)
    x, y = xx * cx, yy * cy
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[j % cy, i % cx], g[j % cy, (i + 1) % cx]
    c, d = g[(j + 1) % cy, i % cx], g[(j + 1) % cy, (i + 1) % cx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

BANDS = 9
# The bands' edges wander a little, as a hand's do, with the odd dry bristle at the very edge.
wander = 0.0026 * np.sin(TAU * (xx + 0.2)) + 0.0016 * np.sin(TAU * (3 * xx + 0.7))
bristle = (noise(40, 256, 1) - 0.5) * 0.003
p = (yy + wander + bristle) * BANDS
f = p - np.floor(p)
edge = (np.abs(f - 0.5) - 0.25) / BANDS           # below 0: inside a black band
black = smooth(0.0012, -0.0012, edge)

# Brush strokes along the bands, and a soft roll of light over each so they read as thick paint.
strokes = noise(5, 200, 2) * 0.6 + noise(12, 90, 3) * 0.4 - 0.5
cloud = noise(3, 5, 4) - 0.5
roll = np.cos(TAU * f)                            # 1 in the middle of the cream, -1 in the black
cream = np.stack([247 + 14 * strokes + 6 * cloud, 240 + 15 * strokes + 8 * cloud, 220 + 20 * strokes + 12 * cloud], -1)
cream -= (1 - np.clip(roll, 0, 1))[..., None] ** 3 * np.array([16, 18, 22], np.float32)
ink = np.stack([34 + 22 * strokes + 8 * cloud, 37 + 23 * strokes + 8 * cloud, 44 + 26 * strokes + 10 * cloud], -1)
ink += (np.clip(-roll, 0, 1) ** 2 * 10)[..., None]
col = cream * (1 - black[..., None]) + ink * black[..., None]
# The step where one coat ends: a thin light on the black's upper edge, a soft shadow under it.
col += (np.exp(-((edge + 0.0016) / 0.0012) ** 2) * 26)[..., None] * black[..., None]
col *= (1 - 0.13 * np.exp(-(edge / 0.005) ** 2) * (1 - black))[..., None]

def draw(fn):
    # One wrapped layer drawn at twice the size.
    k = S * 2
    im = Image.new('L', (k * 3, k * 3), 0)
    d = ImageDraw.Draw(im)
    fn(lambda x, y: ((x + 1) * k, (y + 1) * k), d, k)
    a = np.asarray(im, np.float32)
    out = np.zeros((k, k), np.float32)
    for i in range(3):
        for j in range(3):
            out = np.maximum(out, a[j * k:(j + 1) * k, i * k:(i + 1) * k])
    return np.asarray(Image.fromarray(out.astype(np.uint8)).resize((S, S), Image.LANCZOS), np.float32) / 255

mid = lambda n: (n + 0.5) / BANDS                 # the middle of black band n
rnd = np.random.default_rng(313)

def scratches(at, d, k):
    def line(pts, w):
        pts = [at(*q) for q in pts]
        d.line(pts, fill=255, width=int(w * k), joint='curve')
        for q in (pts[0], pts[-1]):
            r = w * k * 0.42
            d.ellipse((q[0] - r, q[1] - r, q[0] + r, q[1] + r), fill=255)
    def tally(x, y, h, n):
        for g in range(n):
            x0 = x + g * h * 1.55
            for i in range(4):
                j = rnd.normal(0, h * 0.035, 3)
                line([(x0 + i * h * 0.27 + j[0], y - h / 2 + j[1]), (x0 + i * h * 0.27 + j[2], y + h / 2)], 0.0036)
            line([(x0 - h * 0.2, y + h * 0.34), (x0 + h * 1.02, y - h * 0.32)], 0.0036)
    def gull(x, y, r):
        a = np.linspace(0, np.pi, 12)
        for s in (-1, 1):
            line([(x + s * (r * 0.5 - r * 0.5 * np.cos(q)), y - np.sin(q) * r * 0.42) for q in a], 0.0038)
    H = 0.031
    for n, tallies, gulls in (
        (0, ((0.06, 3),), ((0.7, 0.032), (0.79, 0.022))), (1, ((0.55, 4),), ()), (2, ((0.24, 2),), ((0.04, 0.03), (0.12, 0.02))),
        (3, ((0.7, 3),), ((0.38, 0.03),)), (4, ((0.1, 4),), ((0.82, 0.024),)), (5, ((0.44, 2),), ((0.68, 0.032), (0.77, 0.022))), (6, ((0.8, 2), (0.22, 3)), ()),
        (7, ((0.58, 3),), ((0.12, 0.03), (0.2, 0.02))), (8, ((0.34, 2),), ((0.86, 0.028),)),
    ):
        for x, many in tallies:
            tally(x, mid(n), H, many)
        for q, (x, r) in enumerate(gulls):
            gull(x, mid(n) + (0.008 if q == 0 else -0.004), r)

chalk = draw(scratches) * (0.72 + 0.28 * noise(140, 140, 6))
col = col * (1 - chalk[..., None] * 0.86) + np.array((232, 230, 220), np.float32) * chalk[..., None] * 0.86

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin47-base.png'))

# The searchlight: one round pool of warm light with a soft skirt, crossing the car, seen best on the
# black.
def lamp(phase):
    dx = (xx - phase + 0.5) % 1 - 0.5
    cy = 0.5 + 0.12 * np.sin(TAU * phase)
    dy = (yy - cy + 0.5) % 1 - 0.5
    r = np.hypot(dx, dy)
    a = 0.36 * smooth(0.26, 0.2, r) + 0.2 * np.exp(-(r / 0.24) ** 2)
    a = a * (0.55 + 0.45 * black)
    im = np.zeros((S, S, 4), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = 255, 240, 196
    im[..., 3] = (np.clip(a, 0, 0.6) * 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').filter(ImageFilter.GaussianBlur(2)).resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    lamp(k / 4).save(os.path.join(OUTDIR, f'skin47-glow{k + 1}.png'))

# The picker swatch: a close look at the tile with its light.
sw = base.copy(); sw.alpha_composite(lamp(0.3))
sw.crop((30, 30, 286, 286)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-jailbird.png'))
