# The Sunrise wrap's Roblox tiles (skin 49, tools/jobskins/apply.mjs; the Coast to Coast race's prize
# for Gold in all four forecasts): the sky at the end of the road. Last stars in indigo, violet and
# rose burning down to orange and gold, long streaks of cloud lit from under, and the sun coming up
# behind the desert's mesas, twice a tile so a door and a roof each hold a whole dawn. The first
# light runs along the clouds at 4 moments for client/SkinMotion. Plus the picker swatch.
#   python3 tools/models/skins-roblox/sunrise.py   (writes tools/models/skins/skin49-*.png;
#   run it again after tools/models/skins.mjs, which bakes skin 49 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
TAU = 2 * np.pi
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S

def noise(cx, cy, seed):
    # Smooth noise that repeats every tile, 0..1; cx by cy cells, so it can be drawn out long.
    g = np.random.default_rng(seed).random((cy, cx)).astype(np.float32)
    x, y = xx * cx, yy * cy
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[j % cy, i % cx], g[j % cy, (i + 1) % cx]
    c, d = g[(j + 1) % cy, i % cx], g[(j + 1) % cy, (i + 1) % cx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def ramp(t, stops):
    t = np.clip(t, 0, 1)
    pos = [s[0] for s in stops]
    return np.stack([np.interp(t, pos, [s[1][k] for s in stops]) for k in range(3)], -1)

def lay(col, rgb, a):
    return col * (1 - np.clip(a, 0, 1)[..., None]) + np.asarray(rgb, np.float32) * np.clip(a, 0, 1)[..., None]

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# Two dawns down the tile, h from 0 (night overhead) to 1 (the ground), the second half a tile along.
H = 0.78                                   # where the horizon stands
# (Begun a quarter of a dawn in: a tile starts at the top of a panel, so a door gets its sun.)
yd = (yy + 0.125) % 1
half = np.floor(yd * 2)
h = yd * 2 - half
u = (xx + 0.5 * half) % 1
SUN = 0.5                                  # where along the tile the sun comes up
du = u - SUN                               # -0.5 .. 0.5

bend = 0.03 * np.sin(TAU * (xx + 0.2)) + 0.05 * (noise(4, 6, 1) - 0.5)
SKY = [(0, (30, 22, 78)), (0.16, (58, 30, 112)), (0.32, (122, 40, 138)), (0.47, (205, 58, 124)), (0.61, (246, 98, 76)), (0.72, (255, 150, 48)), (0.8, (255, 205, 92))]
near = np.exp(-(du / 0.24) ** 2)
col = ramp(np.clip(h + bend * step(0.02, 0.2, h), 0, 1) * (0.93 + 0.1 * near), SKY)

# Rays fanning up from the sun, faint and soft-edged.
ax, ay = du, (H - h) * 0.5
ang = np.arctan2(ay + 0.004, ax)
ray = step(-0.15, 0.6, np.cos(ang * 18)) * step(0.03, 0.09, np.hypot(ax, ay)) * np.exp(-np.hypot(ax, ay) / 0.2)
col = lay(col, (255, 214, 120), ray * 0.42 * (h < H + 0.02))

# Clouds: long torn streaks, plum on top and lit gold and pink from under.
def cloud(dy):
    # The streaks' thickness dy further down.
    k = int(dy * S)
    n = 0.6 * noise(3, 22, 5) + 0.28 * noise(7, 44, 6) + 0.12 * noise(17, 90, 7)
    return np.roll(n, -k, 0)
band = step(0.12, 0.3, h) * (1 - step(0.62, 0.74, h))
body = step(0.56, 0.68, cloud(0)) * band
under = np.clip(body - step(0.56, 0.68, cloud(0.011)) * band, 0, 1)
col = lay(col, ramp(h, [(0.1, (44, 26, 92)), (0.4, (126, 38, 116)), (0.7, (214, 78, 84))]), body * 0.72)
lit = ramp(h, [(0.15, (232, 92, 160)), (0.42, (255, 150, 120)), (0.66, (255, 224, 150))])
col = lay(col, lit, under * 1.0)

# The sun, half up.
d = np.hypot(ax, ay)
col = lay(col, (255, 190, 80), 0.75 * np.exp(-(d / 0.075) ** 2))
disc = 1 - step(0.047, 0.05, d)
col = col * (1 - disc[..., None]) + ramp((H - h) / 0.1, [(0, (255, 226, 120)), (1, (255, 250, 226))]) * disc[..., None]

# Mesas in three ranks, each darker and nearer, down into the night the next dawn starts with.
def ridge(seed, base, tall, steepness, n):
    r = np.random.default_rng(seed)
    top = np.zeros(S, np.float32)
    x = np.arange(S) / S
    for k in range(n):
        c, w, t = (k + 0.2 + 0.6 * r.random()) / n, (0.25 + 0.3 * r.random()) / n, tall * (0.45 + 0.55 * r.random())
        dd = np.abs((x - c + 0.5) % 1 - 0.5)
        top = np.maximum(top, t * (1 - step(w, w + steepness / n, dd)))
        # (A step lower down, as the rock breaks.)
        top = np.maximum(top, t * 0.5 * (1 - step(w * 1.5, w * 1.5 + steepness / n, dd)))
    top += 0.004 * np.sin(TAU * x * 5) + 0.003 * np.sin(TAU * x * 13 + 1)
    return base - top
ground = np.zeros((S, S), np.float32)
ui = np.clip((u * S).astype(int), 0, S - 1)
aa = 0.004
for seed, base, tall, st, n, hi, lo in [
    (3, 0.815, 0.075, 0.16, 5, (196, 70, 92), (150, 48, 104)),
    (8, 0.865, 0.085, 0.12, 4, (124, 38, 96), (88, 30, 98)),
    (15, 0.93, 0.08, 0.1, 3, (58, 24, 84), (30, 22, 78)),
]:
    top = ridge(seed, base, tall, st, n)[ui]
    m = step(-aa, aa, h - top)
    ground = np.maximum(ground, m)
    face = ramp((h - top) / 0.12, [(0, hi), (1, lo)])
    # The rim the sun catches, brightest near it.
    rim = m * np.exp(-((h - top) / 0.007) ** 2) * (0.25 + 0.75 * near)
    col = col * (1 - m[..., None]) + face * m[..., None]
    col = lay(col, (255, 190, 110), rim * (0.8 if seed != 15 else 0.35))

# The last stars.
stars = np.zeros((S, S), np.float32)
r = np.random.default_rng(49)
pts = []
for _ in range(120):
    x, hh, k = r.random(), 0.01 + 0.24 * r.random() ** 1.4, int(r.integers(0, 2))
    pts.append((x * S, ((hh + k) / 2 - 0.125) % 1 * S, 0.8 + 1.5 * r.random() ** 3, r.random()))
def starfield(level):
    im = Image.new('L', (S, S), 0); dr = ImageDraw.Draw(im)
    for x, y, q, ph in pts:
        v = level(ph)
        for ox in (-S, 0, S):
            dr.ellipse([x + ox - q, y - q, x + ox + q, y + q], fill=int(255 * v))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255
col = lay(col, (255, 240, 250), starfield(lambda p: 0.55 + 0.35 * p) * (1 - body))

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin49-base.png'))

# The light: it runs out along the clouds from the sun, the rays breathe and the stars twinkle.
def sheen(phase):
    out = 0.5 + 0.5 * np.cos(TAU * (np.abs(du) * 2 - phase))
    a = under * (0.15 + 0.85 * out ** 3) * 0.85
    a = np.maximum(a, ray * (h < H) * 0.3 * (0.5 + 0.5 * np.cos(TAU * (phase + 0.1))))
    a = np.maximum(a, 0.45 * np.exp(-(d / 0.06) ** 2) * (1 - ground) * (0.6 + 0.4 * np.cos(TAU * phase)))
    tw = starfield(lambda p: max(0, np.cos(TAU * (p - phase))) ** 2) * (1 - body)
    a = np.maximum(a, tw)
    rgb = lay(np.broadcast_to(np.array((255, 214, 130), np.float32), (S, S, 3)), (255, 246, 255), tw)
    im = np.dstack([rgb, np.clip(a, 0, 0.9) * 255]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    sheen(k / 4).save(os.path.join(OUTDIR, f'skin49-glow{k + 1}.png'))

# The picker swatch: one dawn, its sun in the middle.
sw = base.copy(); sw.alpha_composite(sheen(0.1))
sw = np.roll(np.asarray(sw), OUT // 8, 0)
Image.fromarray(sw).crop((136, 14, 376, 254)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-sunrise.png'))
