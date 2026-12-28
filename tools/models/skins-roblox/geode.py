# The Geode wrap's Roblox tiles (skin 48, tools/jobskins/apply.mjs; Canary Deep's prize for all 12
# gem veins): dark mine rock broken open on geodes, each a thin pale rind, bands of agate from plum
# to rose, and a heart of cut violet and pink crystal, with a glint sliding over them at 4 moments
# for client/SkinMotion, plus the picker swatch.
#   python3 tools/models/skins-roblox/geode.py   (writes tools/models/skins/skin48-*.png; run it
#   again after tools/models/skins.mjs, which bakes skin 48 from its rougher shader)
from PIL import Image, ImageFilter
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

def cells(pts):
    # The nearest of a scatter of points (the tile wrapped): its number, and how far in from the
    # edge it shares with the next nearest (the true distance, so every edge is one width).
    near = np.full((S, S), 9, np.float32); nxt = near.copy(); who = np.zeros((S, S), np.int32); nextwho = who.copy()
    for n, (px, py) in enumerate(pts):
        dx = (xx - px + 0.5) % 1 - 0.5; dy = (yy - py + 0.5) % 1 - 0.5
        d = np.hypot(dx, dy)
        closer = d < near
        nextwho = np.where(closer, who, np.where(d < nxt, n, nextwho))
        nxt = np.where(closer, near, np.minimum(nxt, d))
        near = np.where(closer, d, near); who = np.where(closer, n, who)
    p = np.asarray(pts, np.float32)
    apart = (p[who] - p[nextwho] + 0.5) % 1 - 0.5
    return near, (nxt ** 2 - near ** 2) / (2 * np.hypot(apart[..., 0], apart[..., 1]) + 1e-6), who

rnd = np.random.default_rng(1928)

# The geodes: centre, size, how it's stretched and turned.
GEODES = [(0.27, 0.27, 0.215, 1.18, 0.4), (0.77, 0.6, 0.235, 1.12, -0.5), (0.3, 0.79, 0.15, 1.25, 1.2), (0.7, 0.13, 0.115, 1.1, 0.2)]
wob = (noise(6, 6, 11) - 0.5) * 0.05 + (noise(14, 14, 12) - 0.5) * 0.022
rim = np.full((S, S), 9, np.float32)      # below 0: inside a geode; in tile widths
gx = np.zeros((S, S), np.float32); gy = gx.copy()
which = np.zeros((S, S), np.int32)
for n, (cx, cy, r, long, turn) in enumerate(GEODES):
    dx = (xx - cx + 0.5) % 1 - 0.5; dy = (yy - cy + 0.5) % 1 - 0.5
    u = dx * np.cos(turn) + dy * np.sin(turn); v = -dx * np.sin(turn) + dy * np.cos(turn)
    d = np.hypot(u / long, v) - r + wob
    m = d < rim
    rim = np.where(m, d, rim); gx = np.where(m, dx, gx); gy = np.where(m, dy, gy); which = np.where(m, n, which)

# The rock: dark, cut in broad chipped planes, each lit its own way, with fine grain and a few
# hair cracks showing violet.
_, edge, who = cells(rnd.random((46, 2)))
tone = rnd.random(46)[who]
grain = (noise(256, 256, 1) - 0.5) * 0.6 + (noise(90, 90, 2) - 0.5) * 0.4
rock = np.stack([44 + 20 * tone + 16 * grain, 38 + 17 * tone + 15 * grain, 56 + 22 * tone + 18 * grain], -1)
chip = np.exp(-(edge / 0.0026) ** 2)
rock += (chip * 17 * (tone > 0.45))[..., None]
rock -= (chip * 13 * (tone <= 0.45))[..., None]
veinline = np.exp(-(edge / 0.0022) ** 2) * smooth(0.56, 0.75, noise(5, 5, 7))
rock = rock * (1 - veinline[..., None] * 0.8) + np.array([190, 110, 255], np.float32) * veinline[..., None] * 0.8

# Agate, from the rind in: each band its own colour, soft where they meet, the bands wavering.
depth = np.clip(-rim, 0, 1)
size = np.array([g[2] for g in GEODES], np.float32)[which]
band = depth / size + (noise(18, 18, 21) - 0.5) * 0.035
STOPS = [(0.0, (246, 226, 214)), (0.045, (238, 196, 205)), (0.075, (120, 54, 128)), (0.13, (92, 38, 122)), (0.165, (214, 120, 196)),
         (0.2, (244, 190, 226)), (0.235, (150, 72, 178)), (0.29, (106, 48, 158)), (0.325, (232, 150, 220)), (0.36, (255, 226, 244)), (0.4, (170, 96, 214))]
agate = np.zeros((S, S, 3), np.float32)
at = [s[0] for s in STOPS]
for c in range(3):
    agate[..., c] = np.interp(band, at, [s[1][c] for s in STOPS])
agate += ((np.sin(band * 210) * 0.5) * 11)[..., None]

# The heart: crystal points crowding in from the wall, each a cell with a bright facet, a mid one
# and a dark one meeting on a ridge that runs toward the geode's middle.
P = rnd.random((620, 2))
nearC, edgeC, whoC = cells(P)
px, py = P[whoC, 0], P[whoC, 1]
lx = (xx - px + 0.5) % 1 - 0.5; ly = (yy - py + 0.5) % 1 - 0.5
inward = np.arctan2(-gy, -gx)
# (Each crystal leans its own way about that line; taken at its own middle so its facets are flat.)
cxs = np.array([g[0] for g in GEODES], np.float32)[which]; cys = np.array([g[1] for g in GEODES], np.float32)[which]
own = np.arctan2(-((py - cys + 0.5) % 1 - 0.5), -((px - cxs + 0.5) % 1 - 0.5)) + (rnd.random(620)[whoC] - 0.5) * 1.3
ang = (np.arctan2(ly, lx) - own) % TAU
facet = np.floor(ang / (TAU / 3)).astype(int) % 3
hue = rnd.random(620)[whoC]
lit = np.array([1.0, 0.7, 0.46], np.float32)[(facet + (hue * 7).astype(int)) % 3]
violet = np.array([150, 82, 255], np.float32); rose = np.array([255, 120, 214], np.float32); pale = np.array([236, 206, 255], np.float32)
gem = violet * (1 - smooth(0.55, 0.8, hue))[..., None] + rose * smooth(0.55, 0.8, hue)[..., None]
gem = gem * lit[..., None] + pale * (np.clip(lit - 0.75, 0, 1) * 0.55)[..., None]
gem += (np.exp(-(edgeC / 0.0011) ** 2) * 46)[..., None]
deep = smooth(0.4, 1.0, band)
gem *= (1.06 - 0.34 * deep)[..., None]

heart = smooth(0.385, 0.4, band)[..., None]
inside = agate * (1 - heart) + gem * heart
shade = np.exp(-((band - 0.4) / 0.05) ** 2) * heart[..., 0]
inside *= (1 - 0.42 * shade)[..., None]

within = smooth(0.001, -0.001, rim)[..., None]
col = rock * (1 - 0.45 * np.exp(-(np.clip(rim, 0, 1) / 0.012) ** 2))[..., None] * (1 - within) + inside * within

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin48-base.png'))

# The glint: a soft slanted band of light that catches single crystals as it passes, and barely
# touches the rock.
flash = rnd.random(620)[whoC]
def glint(phase):
    along = (xx + yy * 1.0 - phase) % 1
    sweep = np.exp(-((along - 0.5) / 0.1) ** 2)
    twinkle = (0.5 + 0.5 * np.cos(TAU * (flash - phase))) ** 6
    h = heart[..., 0] * within[..., 0]
    a = h * (0.5 * sweep * (0.35 + 0.65 * (lit > 0.9)) + 0.5 * twinkle * (lit > 0.6)) + within[..., 0] * (1 - h) * 0.2 * sweep + veinline * (1 - within[..., 0]) * (0.25 + 0.35 * sweep)
    im = np.zeros((S, S, 4), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = 255, 226, 255
    im[..., 3] = (np.clip(a, 0, 0.72) * 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').filter(ImageFilter.GaussianBlur(1.2)).resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    glint(k / 4).save(os.path.join(OUTDIR, f'skin48-glow{k + 1}.png'))

# The picker swatch: a close look at the biggest geode with its glint.
sw = base.copy(); sw.alpha_composite(glint(0.3))
sw.crop((22, 22, 278, 278)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-geode.png'))
