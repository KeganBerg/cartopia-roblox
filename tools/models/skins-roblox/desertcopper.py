# The Desert Copper wrap's Roblox tiles (skin 44, tools/jobskins/apply.mjs; the Sundown Badlands'
# prize for all 25 gold nuggets): beaten copper in wavy layers like the canyon's rock, from deep
# red-brown to bright rose gold, veins of raw gold along some of the layers, a bloom of blue-green
# patina where copper ages, and a warm sunset sheen that slides over it at 4 moments for
# client/SkinMotion, plus the picker swatch.
#   python3 tools/models/skins-roblox/desertcopper.py   (writes tools/models/skins/skin44-*.png;
#   run it again after tools/models/skins.mjs, which bakes skin 44 from its rougher shader)
from PIL import Image, ImageFilter
import numpy as np
import os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
TAU = 2 * np.pi
rnd = np.random.default_rng(44)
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

# The layers: a height that climbs once up the tile, bent into waves, cut into beds.
BEDS = 9
bend = 0.05 * np.sin(TAU * (xx + 0.15 * np.sin(TAU * yy))) + 0.022 * np.sin(TAU * (3 * xx + yy)) + 0.05 * (noise(6, 1) - 0.5)
h = (yy + bend) * BEDS
bed = np.floor(h).astype(int) % BEDS
inbed = h - np.floor(h)
tone = np.array([0.30, 0.62, 0.44, 0.78, 0.36, 0.56, 0.86, 0.40, 0.68], np.float32)[bed]
COPPER = [(0, (62, 22, 14)), (0.3, (122, 50, 28)), (0.55, (184, 88, 46)), (0.78, (226, 134, 82)), (1, (255, 196, 150))]
# Each bed rounds over from a lit top edge to a shaded foot, brushed along its length.
brushed = np.stack([noise(c, 20 + c) for c in (64, 128)]).mean(0)
grain = np.asarray(Image.fromarray((np.tile(rnd.random((S, S // 32)).repeat(32, 1), (1, 1)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
t = tone + 0.2 * (0.5 - inbed) + 0.05 * (brushed - 0.5) + 0.07 * (grain - 0.5)

# Hammer marks: shallow dents, each lit on one side (the nearest two dent centres, wrapped).
N = 13
cx = (np.arange(N)[None, :] + 0.5 + 0.34 * (rnd.random((N, N)) - 0.5) * 2) / N
cy = (np.arange(N)[:, None] + 0.5 + 0.34 * (rnd.random((N, N)) - 0.5) * 2) / N
near = np.full((S, S), 9.0, np.float32); lit = np.zeros((S, S), np.float32)
gi, gj = np.floor(xx * N).astype(int), np.floor(yy * N).astype(int)
for dj in (-1, 0, 1):
    for di in (-1, 0, 1):
        i, j = gi + di, gj + dj
        dx = xx - (cx[j % N, i % N] + i // N)
        dy = yy - (cy[j % N, i % N] + j // N)
        d = np.sqrt(dx * dx + dy * dy) * N
        closer = d < near
        near = np.where(closer, d, near)
        lit = np.where(closer, (dx + dy) * N, lit)
t += 0.13 * lit * np.clip(1.1 - near, 0, 1)
col = ramp(t, COPPER)

# The dark seam between beds, and raw gold running along three of them, thick and thin.
seam = np.exp(-(np.minimum(inbed, 1 - inbed) / 0.045) ** 2)
col *= (1 - 0.5 * seam)[..., None]
vein = np.isin(bed, (1, 4, 7))
wide = 0.05 + 0.13 * noise(9, 5) ** 1.5
at = 0.52 + 0.22 * np.sin(TAU * (2 * xx + bed * 0.37)) + 0.16 * (noise(14, 6) - 0.5)
gold = np.where(vein, np.clip(1 - np.abs(inbed - at) / wide, 0, 1), 0)
gold = np.clip(gold * 2.2, 0, 1) * np.clip(noise(7, 8) * 3 - 0.7, 0, 1)
GOLD = ramp(0.45 + 0.5 * (at - inbed) / wide * 0.5 + 0.25 * (noise(90, 9) - 0.2), [(0, (150, 92, 20)), (0.5, (246, 184, 52)), (1, (255, 240, 170))])
col = col * (1 - gold[..., None]) + GOLD * gold[..., None]

# Patina: blue-green, gathered in the seams and spread in a few soft blooms.
bloom = np.clip((noise(5, 11) * 0.65 + noise(17, 12) * 0.35 - 0.56) * 5, 0, 1)
speck = np.clip((noise(60, 13) * 0.6 + noise(140, 14) * 0.4 - 0.4) * 4, 0, 1)
pat = np.clip(bloom * (0.3 + 0.7 * speck) * (0.55 + 0.6 * seam), 0, 0.88) * (1 - gold)
PAT = ramp(0.35 + 0.5 * noise(40, 15) - 0.25 * (inbed - 0.5), [(0, (18, 92, 88)), (0.5, (54, 158, 142)), (1, (150, 220, 196))])
col = col * (1 - pat[..., None]) + PAT * pat[..., None]

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin44-base.png'))

# The sheen: a broad low-sun glow sliding along the layers, brighter on the gold, with a few glints.
def sheen(phase):
    wave = 0.5 + 0.5 * np.cos(TAU * (xx + yy + 0.12 * np.sin(TAU * yy) - phase))
    a = wave ** 7 * (0.3 + 0.12 * lit * np.clip(1.1 - near, 0, 1)) + gold * wave ** 2 * 0.55
    glint = np.clip(noise(120, 31) - 0.86, 0, 1) * 6 * (0.5 + 0.5 * np.cos(TAU * (noise(24, 32) * 4 - phase)))
    a = np.clip(a + 0.5 * glint, 0, 0.8)
    im = np.zeros((S, S, 4), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = 255, 214, 150
    im[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').filter(ImageFilter.GaussianBlur(1.5)).resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    sheen(k / 4).save(os.path.join(OUTDIR, f'skin44-glow{k + 1}.png'))

# The picker swatch: a close look at the tile with its light.
sw = base.copy(); sw.alpha_composite(sheen(0.15))
sw.crop((130, 20, 386, 276)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-desertcopper.png'))
