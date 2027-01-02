# The shop signs' raised letters and trade symbols (shared/ShopSigns): writes
#   src/shared/Letters.luau         each one's size, in capital heights, for laying words out
#   tools/models/props/letters.json each one's mesh, which tools/models/build.mjs packs ("letters:<font>:<code>")
# Run by hand when a font or symbol changes, then commit both:
#   npm i --prefix <dir> @fontsource/poppins ... @phosphor-icons/core   (the packages in FONTS, and the icons)
#   pip install fonttools brotli skia-pathops mapbox_earcut numpy
#   python3 tools/letters/build.py <dir>/node_modules
# Every font is under the SIL Open Font License; the symbols are Phosphor Icons (MIT).
import json, math, os, re, sys
import numpy as np, pathops, mapbox_earcut as earcut
from fontTools.pens.recordingPen import RecordingPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '../..')
MODULES = sys.argv[1]
UPPER = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&'-.!"
BOTH = UPPER + 'abcdefghijklmnopqrstuvwxyz'
FONTS = {
    'poppins': ('poppins/files/poppins-latin-700-normal', BOTH),
    'playfair': ('playfair-display/files/playfair-display-latin-800-normal', BOTH),
    'abril': ('abril-fatface/files/abril-fatface-latin-400-normal', BOTH),
    'pacifico': ('pacifico/files/pacifico-latin-400-normal', BOTH),
    'limelight': ('limelight/files/limelight-latin-400-normal', BOTH),
    'josefin': ('josefin-sans/files/josefin-sans-latin-700-normal', UPPER),
    'cinzel': ('cinzel/files/cinzel-latin-700-normal', UPPER),
    'righteous': ('righteous/files/righteous-latin-400-normal', UPPER),
    'alfa': ('alfa-slab-one/files/alfa-slab-one-latin-400-normal', UPPER),
}
ICONS = dict(deli='bread', ramen='bowl-steam', boutique='dress', gallery='palette', bagels='cookie', sushi='fish-simple', juice='orange-slice', vinyl='vinyl-record', shoes='sneaker', optics='eyeglasses', bistro='fork-knife', games='game-controller', florist='flower-tulip', tea='coffee', burgers='hamburger', books='book-open', hotel='bed', bank='bank', pharmacy='pill', gym='barbell', dimsum='bowl-food', herbal='leaf', broker='chart-line-up', jeweler='diamond', fish='fish', chowder='shrimp',
    star='star', crown='crown', heart='heart', lightning='lightning', car='car-profile', paw='paw-print',
    surf='waves', rentals='car-profile', post='envelope-simple', souvenir='gift', tackle='anchor-simple', general='basket', diner='cowboy-hat', fondue='fire', skirent='snowflake', tickets='ticket', gear='mountains', bakery='bread', inn='bed', gasshop='gas-pump', lotus='flower-lotus', sun='sun')
WEIGHT = dict(waves='bold')  # (filled, it's waves cut out of a square)
# The towns' sign boards (ShopSigns.town), stretched to each name: half an outline's height at x from
# -1 to 1, `long` times as long as it's high.
def surfboard(x): return (1 - abs(x) ** (2.5 if x > 0 else 5)) ** 0.55  # a nose at one end, a squarer tail
def plaque(long):  # carved: scooped corners, a round boss at each end
    r, k, half = 0.17, 0.27, long / 2 - 0.27
    arc = lambda cx, cy, rad, a, b, n: [(cx + rad * math.cos(math.radians(a + (b - a) * i / n)), cy + rad * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]
    right = arc(half, -0.5, r, 180, 90, 6) + arc(half, 0, k, -90, 90, 10) + arc(half, 0.5, r, 270, 180, 6)
    return right + [(-x, -y) for x, y in right]
def plate(long):  # sheet steel, its corners cut off
    a, c = long / 2, 0.16
    return [(a - c, -.5), (a, -.5 + c), (a, .5 - c), (a - c, .5), (c - a, .5), (-a, .5 - c), (-a, c - .5), (c - a, -.5)]
N = 28
xs = [-math.cos(math.pi * i / N) for i in range(N + 1)]
BOARDS = dict(surf=[(x * 3.5, -surfboard(x) / 2) for x in xs] + [(x * 3.5, surfboard(x) / 2) for x in xs[-2:0:-1]], plaque=plaque(7), plate=plate(6))
FLAT = 0.006  # how far a curve's chord may stray from it, in capital heights


def flatten(ops, tol):
    out, c, p = [], [], (0, 0)
    def curve(q):  # de Casteljau until flat
        a, b = np.array(q[0], float), np.array(q[-1], float)
        d = b - a
        n = math.hypot(*d) or 1e-9
        far = max((abs(d[0] * (m[1] - a[1]) - d[1] * (m[0] - a[0])) / n if n > 1e-6 else math.hypot(m[0] - a[0], m[1] - a[1])) for m in q[1:-1])
        if far < tol * 1.3:
            c.append(tuple(b))
            return
        left, right, pts = [q[0]], [q[-1]], list(q)
        while len(pts) > 1:
            pts = [((u[0] + v[0]) / 2, (u[1] + v[1]) / 2) for u, v in zip(pts, pts[1:])]
            left.append(pts[0]); right.append(pts[-1])
        curve(left); curve(right[::-1])
    for op, a in ops:
        if op == 'moveTo':
            if len(c) > 2: out.append(c)
            c, p = [a[0]], a[0]
        elif op == 'lineTo':
            c.append(a[0]); p = a[0]
        elif op == 'curveTo':
            curve([p, *a]); p = a[-1]
        elif op == 'qCurveTo':
            pts = list(a)
            if pts[-1] is None:
                pts = pts[:-1]
                p = ((pts[-1][0] + pts[0][0]) / 2, (pts[-1][1] + pts[0][1]) / 2)
                pts.append(p); c = [p]
            for i in range(len(pts) - 1):
                m = pts[i]
                e = pts[i + 1] if i == len(pts) - 2 else ((m[0] + pts[i + 1][0]) / 2, (m[1] + pts[i + 1][1]) / 2)
                curve([p, m, e]); p = e
        else:
            if len(c) > 2: out.append(c)
            c = []
    if len(c) > 2: out.append(c)
    done = []
    for c in out:  # no doubled points
        k = [q for i, q in enumerate(c) if math.dist(q, c[i - 1]) > tol * 0.1]
        if len(k) > 2: done.append(k)
    return done


def outline(draw, tol_of):
    path = pathops.Path()
    draw(path)
    path.simplify(fix_winding=True, keep_starting_points=False)
    pen = RecordingPen()
    path.draw(pen)
    return flatten(pen.value, tol_of)


def area(c): return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(c, c[1:] + c[:1])) / 2
def within(q, c):
    r = False
    for a, b in zip(c, c[-1:] + c[:-1]):
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]: r = not r
    return r


DEPTH = 0.2
def solid(contours, x0, y0, w, h):
    """The outline stood up as a solid about its own middle, its face to -z (so it's mirrored in x)."""
    cs = sorted(([(-(x - x0 - w / 2), y - y0 - h / 2) for x, y in c] for c in contours), key=lambda c: -abs(area(c)))
    outer = []
    for c in cs:
        over = [o for o in cs if o is not c and abs(area(o)) > abs(area(c)) and within(c[0], o)]
        if len(over) % 2 == 0: outer.append([c])
        else: [o for o in outer if o[0] in over][-1].append(c)
    pos, nrm, idx = [], [], []
    def vert(x, y, z, n):
        pos.extend((round(x, 4), round(y, 4), round(z, 4))); nrm.extend(round(v, 3) for v in n)
        return len(pos) // 3 - 1
    def tri(a, b, c, n):  # wound to face n
        A, B, C = (np.array(pos[i * 3:i * 3 + 3]) for i in (a, b, c))
        idx.extend((a, b, c) if np.dot(np.cross(B - A, C - A), n) > 0 else (a, c, b))
    for group in outer:
        flat = [q for c in group for q in c]
        ends = np.cumsum([len(c) for c in group]).astype(np.uint32)
        tris = earcut.triangulate_float64(np.array(flat, np.float64), ends).reshape(-1, 3)
        for z, n in ((-DEPTH / 2, (0, 0, -1)), (DEPTH / 2, (0, 0, 1))):
            base = [vert(x, y, z, n) for x, y in flat]
            for a, b, c in tris: tri(base[a], base[b], base[c], n)
        for k, c in enumerate(group):
            c = c if (area(c) > 0) == (k == 0) else c[::-1]  # (the solid on the left of each edge)
            m = len(c)
            en = []
            for i in range(m):
                dx, dy = c[(i + 1) % m][0] - c[i][0], c[(i + 1) % m][1] - c[i][1]
                l = math.hypot(dx, dy); en.append((dy / l, -dx / l))
            def at(i, e):  # smooth round curves, sharp at corners
                o = en[i - 1] if e == i else en[i % m]
                n = en[e]
                if n[0] * o[0] + n[1] * o[1] > 0.8:
                    s = (n[0] + o[0], n[1] + o[1]); l = math.hypot(*s); return (s[0] / l, s[1] / l, 0)
                return (*n, 0)
            for i in range(m):
                p, q = c[i], c[(i + 1) % m]
                n0, n1 = at(i, i), at((i + 1) % m, i)
                a, b = vert(*p, -DEPTH / 2, n0), vert(*q, -DEPTH / 2, n1)
                d, e = vert(*p, DEPTH / 2, n0), vert(*q, DEPTH / 2, n1)
                tri(a, b, e, (*en[i], 0)); tri(a, e, d, (*en[i], 0))
    return dict(pos=pos, nrm=nrm, idx=idx)


meshes, lua, shapes = [], [], {}
def bounds(cs):
    xs, ys = [x for c in cs for x, _ in c], [y for c in cs for _, y in c]
    return min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)
def keep(font, code, cs):
    x, y, w, h = bounds(cs)
    meshes.append(dict(name=f'{font}:{code}', sub=solid(cs, x, y, w, h)))
    shapes[f'{font}|{code}'] = [[[(px - x) / w - .5, (py - y) / h - .5] for px, py in c] for c in cs]
    return x, y, w, h
for font, (path, chars) in FONTS.items():
    f = TTFont(f'{MODULES}/@fontsource/{path}.woff2')
    glyphs, cmap = f.getGlyphSet(), f.getBestCmap()
    def draw(ch, tol): return outline(lambda p: glyphs[cmap[ord(ch)]].draw(p.getPen(glyphSet=glyphs)), tol)
    _, foot, _, cap = bounds(draw('H', 1))
    rows = []
    for ch in chars:
        cs = [[(x / cap, y / cap) for x, y in c] for c in draw(ch, FLAT * cap)]
        rows.append('[%s] = { %s }' % (json.dumps(ch), ', '.join('%.3f' % v for v in (glyphs[cmap[ord(ch)]].width / cap, *keep(font, ord(ch), cs)))))
    rows.append('[" "] = { %.3f, 0, 0, 0, 0 }' % (glyphs[cmap[32]].width / cap))
    lua.append('\t%s = { %s },' % (font, ', '.join(rows)))
rows = []
for kind, icon in ICONS.items():
    d = ' '.join(re.findall(r' d="([^"]+)"', open(f'{MODULES}/@phosphor-icons/core/assets/{WEIGHT.get(icon, "fill")}/{icon}-{WEIGHT.get(icon, "fill")}.svg').read()))
    cs = [[(x / 256, -y / 256) for x, y in c] for c in outline(lambda p: parse_path(d, p.getPen()), FLAT * 256)]
    _, _, w, h = keep('icon', kind, cs)
    rows.append('%s = { 1, 0, 0, %.3f, %.3f }' % (kind, w / max(w, h), h / max(w, h)))
lua.append('\ticon = { %s },' % ', '.join(rows))
rows = []
for name, c in BOARDS.items():
    _, _, w, h = keep('board', name, [c])
    rows.append('%s = { 1, 0, 0, %.3f, %.3f }' % (name, w, h))
lua.append('\tboard = { %s },' % ', '.join(rows))
with open(f'{ROOT}/src/shared/Letters.luau', 'w') as f:
    f.write('--!strict\n-- GENERATED by tools/letters/build.py. Don\'t edit by hand.\n-- The sign letters\' sizes in capital heights: { how far on the next one starts, its left edge, its foot,\n-- width, height }. Each is the Catalog model "letters:<font>:<character code>" (a symbol, "letters:icon:<name>").\nreturn {\n' + '\n'.join(lua) + '\n} :: { [string]: { [string]: { number } } }\n')
json.dump(meshes, open(f'{ROOT}/tools/models/props/letters.json', 'w'), separators=(',', ':'))
if len(sys.argv) > 2: json.dump(shapes, open(sys.argv[2], 'w'))
t = [len(m['sub']['idx']) // 3 for m in meshes]
print(len(meshes), 'meshes,', sum(t) // len(t), 'triangles on average,', max(t), 'at most')
