# The Seafoam 1955 wrap's Roblox tiles (skin 46, tools/jobskins/apply.mjs; Velora 1955's prize for all
# 20 vintage postcards): a 1950s two-tone, seafoam enamel with long cream sweeps, a chrome moulding
# along every edge, a pearl flake in the enamel and the little boomerangs of a diner's counter top,
# with a soft showroom light that slides over it at 4 moments for client/SkinMotion, plus the picker
# swatch.
#   python3 tools/models/skins-roblox/seafoam55.py   (writes tools/models/skins/skin46-*.png; run it
#   again after tools/models/skins.mjs, which bakes skin 46 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
TAU = 2 * np.pi
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S

def noise(cells, seed):
    # Smooth noise that repeats every tile, 0..1.
    g = np.random.default_rng(seed).random((cells, cells)).astype(np.float32)
    x, y = xx * cells, yy * cells
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[j % cells, i % cells], g[j % cells, (i + 1) % cells]
    c, d = g[(j + 1) % cells, i % cells], g[(j + 1) % cells, (i + 1) % cells]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def ramp(t, stops):
    t = np.clip(t, 0, 1)
    pos = [s[0] for s in stops]
    return np.stack([np.interp(t, pos, [s[1][k] for s in stops]) for k in range(3)], -1)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# The sweeps: three cream bands across the tile, each swelling and thinning like a side spear.
bend = 0.028 * np.sin(TAU * xx) + 0.009 * np.sin(TAU * (2 * xx + 0.2))
p = (yy + bend) * 3
band = np.floor(p).astype(int) % 3
f = p - np.floor(p)
half = 0.15 + 0.06 * np.sin(TAU * (xx + band / 3 + 0.1))
off = np.abs(f - 0.5) - half                      # below 0: inside the cream; the moulding sits at 0
across = (f - 0.5) / half                         # -1..1 across a sweep
wide = 0.5 - half
deep = np.clip(off / wide, 0, 1)                  # 0 at the moulding, 1 in the middle of the seafoam

# The enamel: seafoam, a little deeper away from the sweeps, clouded and flaked like old pearl paint.
cloud = noise(4, 1) * 0.6 + noise(9, 2) * 0.4 - 0.5
flake = np.clip(noise(256, 3) - 0.78, 0, 1) * 4.5 * (0.6 + 0.4 * noise(12, 4))
SEA = [(0, (190, 238, 220)), (0.45, (132, 212, 190)), (1, (84, 178, 158))]
CREAM = [(0, (255, 251, 236)), (1, (244, 228, 196))]
sea = ramp(0.2 + 0.55 * deep + 0.34 * cloud, SEA) + (flake * 26)[..., None]
cream = ramp(0.3 + 0.42 * across + 0.3 * cloud, CREAM) + (flake * 10)[..., None]
inside = smooth(0.004, -0.004, off)[..., None]
col = sea * (1 - inside) + cream * inside

# Boomerangs on the seafoam, the pattern of a diner's counter: pale, coral and deep green, small.
def stamp(items):
    im = Image.new('L', (S * 2, S * 2), 0)
    d = ImageDraw.Draw(im)
    for x, y, r, a in items:
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                # Two rounded arms bent at the elbow, thickest there.
                ca, sa = np.cos(a), np.sin(a)
                for k in range(61):
                    q = -1 + k / 30
                    px, py = q * 0.92, 0.75 * (1 - np.sqrt(q * q + 0.06)) - 0.3
                    w = (0.12 + 0.2 * (1 - abs(q)) ** 0.8) * r * S * 2
                    cx, cy = (x + ox + (px * ca - py * sa) * r) * S * 2, (y + oy + (px * sa + py * ca) * r) * S * 2
                    if -w < cx < S * 2 + w and -w < cy < S * 2 + w:
                        d.ellipse((cx - w, cy - w, cx + w, cy + w), fill=255)
    return np.asarray(im.resize((S, S), Image.LANCZOS), np.float32) / 255

rnd = np.random.default_rng(55)
spots = []
while len(spots) < 27:
    x, y = rnd.random(2)
    px, py = int(x * S), int(y * S)
    r = 0.019 + 0.005 * rnd.random()
    clear = off[py, px] / 3                       # from the moulding, in tiles
    if clear < r + 0.012:
        continue
    if all(np.hypot(min(abs(x - q[0]), 1 - abs(x - q[0])), min(abs(y - q[1]), 1 - abs(y - q[1]))) > 0.085 for q in spots):
        spots.append((x, y, r, rnd.random() * TAU))
    elif rnd.random() < 0.0005:
        break
for k, (tint, much) in enumerate([((236, 252, 240), 0.7), ((248, 150, 128), 0.75), ((44, 132, 118), 0.5)]):
    m = stamp(spots[k::3])[..., None] * much
    col = col * (1 - m) + np.array(tint, np.float32) * m

# The moulding: a round chrome bead with the sky above and the road below in it, and its shadow.
BEAD = 0.027
side = np.sign(f - 0.5)
q = off / BEAD * side                             # -1 at the bead's top edge, 1 at its foot
shade = np.exp(-(np.clip(np.abs(off + 0.016 * -side) - BEAD, 0, 1) / 0.02) ** 2)
col *= (1 - 0.3 * shade)[..., None]
CHROME = [(0, (232, 242, 246)), (0.2, (255, 255, 255)), (0.44, (176, 198, 206)), (0.52, (74, 92, 102)), (0.62, (120, 142, 150)), (0.84, (226, 234, 236)), (1, (150, 166, 172))]
chrome = ramp((q + 1) / 2 + 0.05 * (noise(6, 7) - 0.5), CHROME)
m = smooth(1.0, 0.86, np.abs(q))[..., None]
col = col * (1 - m) + chrome * m

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin46-base.png'))

# The showroom light: one broad soft bar sliding along the car, brightest on the chrome.
def sheen(phase):
    wave = 0.5 + 0.5 * np.cos(TAU * (xx + 0.5 * bend * 6 - phase))
    a = wave ** 8 * 0.3 + m[..., 0] * wave ** 3 * 0.55 + flake * wave ** 2 * 0.5
    im = np.zeros((S, S, 4), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = 244, 255, 250
    im[..., 3] = (np.clip(a, 0, 0.75) * 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').filter(ImageFilter.GaussianBlur(1.5)).resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    sheen(k / 4).save(os.path.join(OUTDIR, f'skin46-glow{k + 1}.png'))

# The picker swatch: a close look at the tile with its light.
sw = base.copy(); sw.alpha_composite(sheen(0.3))
sw.crop((20, 0, 276, 256)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-seafoam55.png'))
