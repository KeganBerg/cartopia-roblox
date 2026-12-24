# The Coral Reef wrap's Roblox tiles (skin 43, tools/jobskins/apply.mjs; Mango Key's prize for all 30
# seashells): a deep lagoon blue fading to turquoise, coral sprigs in pink, orange and lilac with
# little yellow fish, and sunlight rippling over it all (caustics) at 4 moments for client/SkinMotion,
# plus the picker swatch.
#   python3 tools/models/skins-roblox/coralreef.py   (writes tools/models/skins/skin43-*.png;
#   run it again after tools/models/skins.mjs, which bakes skin 43 from its rougher shader)
from PIL import Image, ImageDraw, ImageFilter
import math, os, random
OUTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skins')
S = 1024; OUT = 512
rnd = random.Random(43)

def wrap_draw(draw_fn):
    # Draws a shape 9 times (offsets of S) so the tile repeats seamlessly.
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            draw_fn(ox, oy)

# Base: lagoon water, deep blue to turquoise in soft bands (tileable: a cosine of y), soft sand
# flecks.
base = Image.new('RGBA', (S, S))
px = base.load()
deep = (8, 74, 122); shallow = (22, 170, 178)
for y in range(S):
    t = 0.5 - 0.5 * math.cos(y / S * 2 * math.pi)
    for x in range(S):
        w = 0.08 * math.sin(x / S * 2 * math.pi * 2 + y / S * 2 * math.pi)
        k = min(1, max(0, t + w))
        px[x, y] = tuple(int(deep[i] + (shallow[i] - deep[i]) * k) for i in range(3)) + (255,)

layer = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
CORAL = [(255, 112, 140), (255, 150, 70), (196, 140, 255), (255, 92, 92), (255, 196, 120)]

def branch(x, y, ang, length, width, col, depth):
    if depth == 0 or length < 6:
        return
    x2 = x + math.cos(ang) * length; y2 = y + math.sin(ang) * length
    def put(ox, oy):
        d.line([(x + ox, y + oy), (x2 + ox, y2 + oy)], fill=col + (255,), width=int(width))
        r = width * 0.55
        d.ellipse([x2 + ox - r, y2 + oy - r, x2 + ox + r, y2 + oy + r], fill=col + (255,))
    wrap_draw(put)
    for s in (-1, 1):
        branch(x2, y2, ang + s * (0.5 + rnd.random() * 0.4), length * (0.62 + rnd.random() * 0.15), max(3, width * 0.72), col, depth - 1)

# Coral sprigs scattered over the tile (each grows "up", -y, from its foot), with a lighter rim.
spots = []
for i in range(14):
    for _ in range(40):
        x, y = rnd.random() * S, rnd.random() * S
        if all(min(abs(x - a), S - abs(x - a)) ** 2 + min(abs(y - b), S - abs(y - b)) ** 2 > 170 ** 2 for a, b in spots):
            spots.append((x, y)); break
for i, (x, y) in enumerate(spots):
    col = CORAL[i % len(CORAL)]
    branch(x, y, -math.pi / 2 + (rnd.random() - 0.5) * 0.5, 34 + rnd.random() * 18, 20, col, 5)
shade = layer.copy()
# A soft dark edge under each sprig so they sit in the paint, then the sprigs.
sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
sh.putalpha(shade.getchannel('A').point(lambda a: int(a * 0.45)))
base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)), (3, 5))
base.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))

# Little yellow fish in twos and threes between the corals.
fish = Image.new('RGBA', (S, S), (0, 0, 0, 0)); f = ImageDraw.Draw(fish)
for i in range(10):
    cx, cy = rnd.random() * S, rnd.random() * S
    face = 1 if rnd.random() < 0.5 else -1
    for k in range(rnd.choice((2, 3))):
        x, y = cx + k * 34 * face, cy + (k % 2) * 20
        def put(ox, oy, x=x, y=y):
            f.ellipse([x + ox - 14, y + oy - 7, x + ox + 14, y + oy + 7], fill=(255, 214, 64, 255))
            f.polygon([(x + ox - 12 * face, y + oy), (x + ox - 24 * face, y + oy - 9), (x + ox - 24 * face, y + oy + 9)], fill=(255, 176, 40, 255))
            f.ellipse([x + ox + 6 * face - 2, y + oy - 3, x + ox + 6 * face + 2, y + oy + 1], fill=(20, 30, 40, 255))
        wrap_draw(put)
base.alpha_composite(fish.filter(ImageFilter.GaussianBlur(0.6)))
base_small = base.resize((OUT, OUT), Image.LANCZOS)
base_small.save(os.path.join(OUTDIR, 'skin43-base.png'))

# Sunlight through the water: a net of soft bright ripples (caustics), drifting over time.
def caustics(phase):
    im = Image.new('L', (S // 2, S // 2), 0); p = im.load()
    N = S // 2
    for y in range(N):
        for x in range(N):
            u, v = x / N * 2 * math.pi, y / N * 2 * math.pi
            a = math.sin(3 * u + 2 * math.sin(2 * v + phase * 2 * math.pi)) + math.sin(3 * v + 2 * math.sin(2 * u - phase * 2 * math.pi))
            val = max(0.0, 1.0 - abs(a) * 1.1)
            p[x, y] = int(255 * val ** 3)
    im = im.resize((S, S), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3))
    glow = Image.new('RGBA', (S, S), (215, 250, 255, 0))
    glow.putalpha(im.point(lambda a: int(a * 0.62)))
    return glow.resize((OUT, OUT), Image.LANCZOS)

for k in range(4):
    caustics(k / 4).save(os.path.join(OUTDIR, f'skin43-glow{k + 1}.png'))

# The picker swatch: a close look at the tile with its light.
sw = base_small.copy(); sw.alpha_composite(caustics(0))
sw.crop((60, 60, 316, 316)).convert('RGB').resize((108, 108), Image.LANCZOS).save(os.path.join(OUTDIR, 'swatch-coralreef.png'))
