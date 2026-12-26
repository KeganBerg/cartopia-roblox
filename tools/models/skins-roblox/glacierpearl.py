# The Glacier Pearl wrap's Roblox tiles (skin 45, tools/jobskins/apply.mjs; Snowcrest Peaks' prize
# for all 25 snow globes): mother of pearl like deep clean ice, milky white running to pale glacier
# blue with soft blush and mint where it catches the light, fine feathers of frost growing over it,
# thin bright cracks far down in it, and a slow northern-lights sheen that slides over it at 4
# moments for client/SkinMotion, plus the picker swatch.
#   python3 tools/models/skins-roblox/glacierpearl.py   (writes tools/models/skins/skin45-*.png;
#   run it again after tools/models/skins.mjs, which bakes skin 45 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import os
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
TAU = 2 * np.pi
rnd = np.random.default_rng(45)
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

def lay(col, rgb, a):
    a = np.clip(a, 0, 1)[..., None]
    return col * (1 - a) + np.array(rgb, np.float32) * a

# The ice: slow folds of milky white and glacier blue, bent through each other like nacre.
fold = np.sin(TAU * (xx + yy + 0.16 * np.sin(TAU * (yy + 0.1)) + 0.09 * np.sin(TAU * (2 * xx - yy))))
fold2 = np.sin(TAU * (2 * xx - yy + 0.2 * np.sin(TAU * (xx + yy)) + 0.3 * (noise(4, 3) - 0.5)))
t = 0.52 + 0.24 * fold + 0.13 * fold2 + 0.16 * (noise(5, 1) - 0.5) + 0.05 * (noise(23, 2) - 0.5)
ICE = [(0, (74, 146, 200)), (0.25, (126, 190, 228)), (0.5, (182, 220, 242)), (0.75, (224, 241, 251)), (1, (252, 254, 255))]
col = ramp(t, ICE)

# Pearl's lines: hair-thin layers following the folds, and its colours: blush and mint on the bends.
line = 0.5 + 0.5 * np.sin(TAU * (t * 17 + 0.5 * noise(9, 4)))
col += ((line - 0.5) * 9)[..., None]
col = lay(col, (255, 206, 226), 0.42 * np.clip(np.cos(TAU * (t * 1.7 + 0.08)) , 0, 1) ** 2 * noise(4, 5))
col = lay(col, (176, 244, 226), 0.46 * np.clip(np.cos(TAU * (t * 1.7 + 0.55)), 0, 1) ** 2 * noise(4, 6))
col = lay(col, (196, 190, 250), 0.3 * np.clip(np.cos(TAU * (t * 1.7 + 0.3)), 0, 1) ** 3 * noise(5, 7))

# Drawn on a sheet that repeats: every stroke is laid nine times, a tile apart.
def sheet(draw, blur):
    im = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(im)
    def stroke(pts, width, v):
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d.line([(x + ox, y + oy) for x, y in pts], fill=v, width=width, joint='curve')
    draw(stroke)
    big = Image.new('L', (S + 128, S + 128))
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            big.paste(im, (64 + ox, 64 + oy))
    return np.asarray(big.filter(ImageFilter.GaussianBlur(blur)).crop((64, 64, 64 + S, 64 + S)), np.float32) / 255

# Cracks deep in the ice: a few long, gently broken lines, each with a soft bright plane beside it.
def cracks(stroke):
    r = np.random.default_rng(12)
    for _ in range(9):
        x, y = r.random(2) * S
        a = r.random() * TAU
        pts = [(x, y)]
        for _ in range(int(r.integers(5, 10))):
            a += (r.random() - 0.5) * 0.7
            n = 40 + r.random() * 60
            x += np.cos(a) * n; y += np.sin(a) * n
            pts.append((x, y))
            if r.random() < 0.45:
                b = a + (0.7 if r.random() < 0.5 else -0.7)
                stroke([(x, y), (x + np.cos(b) * n * 0.8, y + np.sin(b) * n * 0.8)], 2, 150)
        stroke(pts, 3, 230)
crack = sheet(cracks, 1.1)
plane = sheet(cracks, 14)
col = lay(col, (246, 252, 255), np.clip(plane * 1.6, 0, 0.4))
col = lay(col, (255, 255, 255), crack * 0.8)

# Frost feathers: a stem with barbs both sides, shorter to the tip, curling a little.
def feathers(stroke):
    r = np.random.default_rng(21)
    for _ in range(17):
        x, y = r.random(2) * S
        a = r.random() * TAU; bend = (r.random() - 0.5) * 0.09
        n = int(r.integers(12, 22)); step = 9.5
        pts = [(x, y)]
        for k in range(n):
            a += bend
            x += np.cos(a) * step; y += np.sin(a) * step
            pts.append((x, y))
            ln = 46 * (1 - k / n) ** 0.8 * (0.8 + 0.4 * r.random()) * min(1, (k + 2) / 5)
            for s in (-1, 1):
                b = a + s * 0.85
                ex, ey = x + np.cos(b) * ln, y + np.sin(b) * ln
                stroke([(x, y), (ex, ey)], 2, 170)
                for q in (0.45, 0.7):
                    mx, my = x + np.cos(b) * ln * q, y + np.sin(b) * ln * q
                    c = b - s * 0.75
                    stroke([(mx, my), (mx + np.cos(c) * ln * 0.3, my + np.sin(c) * ln * 0.3)], 1, 130)
        stroke(pts, 3, 220)
frost = sheet(feathers, 0.9)
halo = sheet(feathers, 9)
col *= (1 - 0.1 * np.clip(halo * 1.5, 0, 1))[..., None]
col = lay(col, (255, 255, 255), frost * 0.85)

base = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), 'RGB').convert('RGBA').resize((OUT, OUT), Image.LANCZOS)
base.save(os.path.join(OUTDIR, 'skin45-base.png'))

# The sheen: soft curtains of northern lights, mint to violet, and the frost glinting as they pass.
def sheen(phase):
    wave = 0.5 + 0.5 * np.cos(TAU * (xx - yy + 0.14 * np.sin(TAU * (yy + 0.2)) + 0.05 * np.sin(TAU * 2 * xx) - phase))
    hue = 0.5 + 0.5 * np.sin(TAU * (xx + yy + 0.2 * np.sin(TAU * yy) + 0.25))
    rgb = ramp(hue, [(0, (120, 255, 214)), (0.45, (150, 226, 255)), (0.8, (206, 176, 255)), (1, (255, 190, 232))])
    a = 0.34 * wave ** 4 + frost * wave ** 2 * 0.55
    glint = np.clip(noise(130, 31) - 0.87, 0, 1) * 7 * (0.5 + 0.5 * np.cos(TAU * (noise(24, 32) * 4 - phase)))
    rgb = lay(rgb, (255, 255, 255), frost * 0.8 + glint)
    a = np.clip(a + 0.6 * glint, 0, 0.8)
    im = np.dstack([rgb, a * 255]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(im, 'RGBA').filter(ImageFilter.GaussianBlur(1.2)).resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    sheen(k / 4).save(os.path.join(OUTDIR, f'skin45-glow{k + 1}.png'))

# The picker swatch: a close look at the tile with its light.
sw = base.copy(); sw.alpha_composite(sheen(0.15))
sw.crop((130, 20, 386, 276)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-glacierpearl.png'))
