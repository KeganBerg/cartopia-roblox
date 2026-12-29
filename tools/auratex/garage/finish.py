"""Cuts render.py's pictures into the ones the show uses, tears the door and dents it, and keeps them
here as .webp:   python tools/auratex/garage/finish.py <render.py's out folder>"""
import os, sys
import numpy as np
from PIL import Image

SRC, HERE = sys.argv[1], os.path.dirname(os.path.abspath(__file__))
rnd = np.random.default_rng(11)


def load(name, size=None):
    i = Image.open(f'{SRC}/{name}.png').convert('RGBA')
    return i.resize(size, Image.LANCZOS) if size and i.size != size else i


def keep(name, img, q=90):
    img.save(f'{HERE}/{name}.webp', quality=q, alpha_quality=100, method=6)


# The front: two halves that share a strip, and more of it above and below for an upright phone.
front = load('front', (2002, 2048))
px = np.asarray(front).astype(np.float32); px[..., :3] = 255 * (px[..., :3] / 255) ** 0.86 # (the show darkens it round the edges)
# (The ends of the sign's board catch the lamps differently, a glint on one and a shadow on the other: taken out, round their bulbs.)
for x0, x1, rows in ((603, 616, [*range(684, 707), *range(721, 746)]), (1384, 1403, [*range(676, 707), *range(721, 752)])):
    for y in rows: px[y, x0:x1, :3] = np.linspace(px[y, x0 - 1, :3], px[y, x1, :3], x1 - x0 + 2)[1:-1]
front = Image.fromarray(px.astype(np.uint8))
keep('wall', front.crop((0, 512, 1024, 1536))); keep('right', front.crop((978, 512, 2002, 1536)))
tall = Image.new('RGBA', (1024, 1024)); tall.paste(front.crop((489, 0, 1513, 512)), (0, 0)); tall.paste(front.crop((489, 1536, 1513, 2048)), (0, 512))
keep('tall', tall)

panel = load('panel', (1024, 544))
# The windows' glass: a film of dirt, thicker to the edges, and the lamps' sheen slanting over it.
p = np.asarray(panel).astype(np.float32); PX = 160 # (a unit of render.py's)
yy, xx = np.mgrid[0:136, 0:1024] + 0.5; dirt = np.zeros((136, 1024)); sheen = np.zeros((136, 1024))
for c in range(4):
    for s in (-1, 1): # (two panes to a window)
        cx, hw, hh = 512 + ((c - 1.5) * 1.6 + s * 0.329) * PX, 0.307 * PX, 0.21 * PX
        inx, iny = hw - np.abs(xx - cx), hh - np.abs(yy - 67); far = np.minimum(inx, iny); inside = (inx > -4) & (iny > -4)
        dirt += inside * (0.10 + 0.42 * np.exp(-np.maximum(far, 0) / 6) + 0.12 * np.clip((yy - 67) / hh, 0, 1) ** 2)
        d = ((xx - cx) + 0.55 * (yy - 67)) / hw; sheen += inside * (0.30 * np.exp(-((d + 0.35) / 0.22) ** 4) + 0.18 * np.exp(-((d - 0.28) / 0.07) ** 4))
for px_, al_ in (((14, 18, 28), dirt), ((225, 235, 250), sheen)): # (each laid behind the door's own metal)
    top = p[:136]; a0 = top[..., 3:] / 255; a1 = al_[..., None] * (1 - a0); a = a0 + a1
    top[..., :3] = np.where(a > 0, (top[..., :3] * a0 + np.array(px_) * a1) / np.maximum(a, 1e-6), 0); top[..., 3:] = a * 255
panel = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8)); keep('panel', panel, 94)


def ridges(h, w, n, seed):
    """Folds: a few sharp creases at different angles, as light and dark sides (-1..1)."""
    g = np.random.default_rng(seed); yy, xx = np.mgrid[0:h, 0:w] / 100.0; out = np.zeros((h, w), np.float32)
    for _ in range(n):
        a = g.uniform(0, np.pi); k = g.uniform(0.5, 1.3); s = ((xx * np.cos(a) + yy * np.sin(a)) * k + g.uniform(0, 1)) % 1
        out += np.where(s < 0.5, 1, -1) * g.uniform(0.4, 1) * np.minimum(1, np.minimum(np.abs(s - 0.5), np.minimum(s, 1 - s)) * 14)
    return out / n


# The same door ripped down the middle: bent, its edges curled to bare bright metal.
src = np.asarray(panel).astype(np.float32); torn = src.copy()
for row in range(4):
    y0 = row * 136; H = 136; xs = np.arange(1024)[None, :]
    # Each half has a ragged edge of its own, short of the middle (where the picture's cut in two).
    d = np.zeros((H, 1024))
    for side in (-1, 1):
        knots, zig = [0], [rnd.uniform(6, 40)]
        while knots[-1] < H: # (long slanting rips, a short snag now and then)
            step = int(rnd.choice([7, 12, 20, 34, 46]) * rnd.uniform(0.8, 1.2)); way = (-1 if zig[-1] > 26 else 1) * (1 if rnd.random() < 0.75 else -1)
            knots.append(knots[-1] + step); zig.append(float(np.clip(zig[-1] + way * step * rnd.uniform(0.35, 1.5), 4, 52)))
        line = 512 + side * (np.interp(np.arange(H), knots, zig)[:, None] + np.convolve(rnd.normal(0, 1.6, H + 2), [0.3, 0.4, 0.3], 'valid')[:, None])
        half = (xs - 511.5) * side > 0
        d = np.where(half, (xs - line) * side, d) # how far in from the torn edge
    cut = np.clip(d + 0.5, 0, 1)
    lip = 1 + 1.0 * np.exp(-np.maximum(d, 0) / 2.2) - 0.55 * np.exp(-((d - 9) / 5.5) ** 2) + 0.22 * np.exp(-((d - 22) / 9) ** 2)
    fold = 1 + 0.30 * ridges(H, 1024, 4, 20 + row) * np.exp(-np.maximum(d, 0) / 260)
    b = torn[y0:y0 + H]; b[..., :3] = np.clip(b[..., :3] * (lip * fold)[..., None] + (70 * np.exp(-np.maximum(d, 0) / 1.6))[..., None], 0, 255)
    b[..., 3] *= cut
keep('torn', Image.fromarray(torn.astype(np.uint8)), 94)

# A dent: the metal pushed in round where it was hit, creased outwards; only its light and shade.
N = 512; yy, xx = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1; r = np.hypot(xx, yy); a = np.arctan2(yy, xx)
creases = sum(k * np.exp(-(np.abs((a - at + np.pi) % (2 * np.pi) - np.pi) * np.maximum(r, 0.05) / 0.045) ** 2) * np.clip(r / 0.12, 0, 1) * np.exp(-(r / long) ** 2)
              for at, k, long in ((0.5, 0.03, 0.6), (1.9, 0.02, 0.45), (2.9, 0.032, 0.7), (4.1, 0.018, 0.5), (5.3, 0.026, 0.62)))
warp = 1 + 0.16 * np.sin(2 * a + 0.7) + 0.09 * np.sin(3 * a + 2)
bowl = -0.20 / (1 + (r * warp / 0.27) ** 4) - 0.07 * np.exp(-(r * warp / 0.55) ** 2) - creases
soft = np.exp(-(np.arange(-15, 16) / 5) ** 2 / 2); soft /= soft.sum()
for ax in (0, 1): bowl = np.apply_along_axis(lambda v: np.convolve(np.pad(v, 15, 'edge'), soft, 'valid'), ax, bowl)
gy, gx = np.gradient(bowl, 2 / N); L = np.array([-0.35, -0.72, 0.6]); L /= np.linalg.norm(L)
shade = (-gx * L[0] - gy * L[1] + L[2]) / np.sqrt(gx ** 2 + gy ** 2 + 1) - L[2]
shade += 0.10 * np.exp(-((shade - 0.3) / 0.08) ** 2) * (r < 0.6) # a glint where it catches the lamps
al = np.clip(np.abs(shade) * np.where(shade > 0, 1.0, 1.5), 0, np.where(shade > 0, 0.42, 0.8)) * np.clip((0.95 - r) / 0.35, 0, 1)
dent = np.zeros((N, N, 4), np.uint8); dent[..., :3] = np.where(shade > 0, 205, 8)[..., None]; dent[..., 3] = al * 255
keep('dent', Image.fromarray(dent), 95)

keep('bits', load('bits', (512, 512)), 94)
s = load('small', (2304, 512))
keep('fan', s.crop((128, 0, 640, 512)).resize((256, 256), Image.LANCZOS)); keep('guard', s.crop((896, 0, 1408, 512)).resize((256, 256), Image.LANCZOS))
keep('cage', s.crop((1920 - 98, 0, 1920 + 98, 512)).resize((98, 256), Image.LANCZOS))
for k in ('rails', 'wreck', 'room'): keep(k, load(k, (1024, 672)))
