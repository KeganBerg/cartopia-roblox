"""Renders the Lucky Roll's garage (client/Popups/RollShow) as a real 3D scene: Kegan, 2026-12-28,
"redesign garage door graphic style". Needs Blender's Python module:

  pip install bpy==5.3.1
  python tools/auratex/garage/render.py <out> front|panel|bits|small|room|rails [samples] [scale]

What it writes goes through finish.py (cuts, tears, dents), whose .webp files are what's kept here;
tools/auratex/garage.mjs turns those into the uploaded pictures.

Everything is to RollShow's units, 100 to one of Blender's: the doorway is 6.4 x 4.2 in the middle of
the wall (y = 0), x to the right, z up, and you stand at y = -16 looking straight at it."""
import bpy, math, random, sys
from mathutils import Vector, noise

out, what = sys.argv[1], sys.argv[2]
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 96
SCALE = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
R = random.Random(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
S.render.engine = 'CYCLES'
S.cycles.device = 'CPU'
S.cycles.samples = SAMPLES
S.cycles.use_denoising = True
S.cycles.max_bounces = 6
S.cycles.caustics_reflective = S.cycles.caustics_refractive = False
S.render.film_transparent = True
S.view_settings.view_transform = 'AgX'
S.view_settings.look = 'AgX - Medium High Contrast'
S.render.image_settings.file_format = 'PNG'
S.render.image_settings.color_mode = 'RGBA'
W = bpy.data.worlds.new('w'); S.world = W
W.use_nodes = True
BG = W.node_tree.nodes['Background']
BG.inputs[0].default_value = (0.20, 0.25, 0.38, 1); BG.inputs[1].default_value = 0.42


def lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c) + (1,)


MATS = {}
def mat(name, color='#888888', metal=0.0, rough=0.5, wear=0.0, bump=0.0, scale=6.0, emit=0.0, coat=0.0, edge=None, grime=0.0, stretch=None):
    """Paint or metal: uneven roughness, a little bump, grime in patches, edges worn to `edge`."""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; n, l = t.nodes, t.links
    b = n['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(color)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.08
    if emit:
        b.inputs['Emission Color'].default_value = lin(color); b.inputs['Emission Strength'].default_value = emit
    co = n.new('ShaderNodeTexCoord'); mp = n.new('ShaderNodeMapping'); l.new(co.outputs['Object'], mp.inputs[0])
    geo = n.new('ShaderNodeNewGeometry')
    l.new(geo.outputs['Position'], mp.inputs[0])
    if stretch: mp.inputs['Scale'].default_value = stretch
    no = n.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = scale; no.inputs['Detail'].default_value = 8; no.inputs['Roughness'].default_value = 0.62
    l.new(mp.outputs[0], no.inputs['Vector'])
    if wear:
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = 0.3; r.inputs['From Max'].default_value = 0.7
        r.inputs['To Min'].default_value = max(0.03, rough - wear); r.inputs['To Max'].default_value = min(1, rough + wear)
        l.new(no.outputs[0], r.inputs[0]); l.new(r.outputs[0], b.inputs['Roughness'])
    if bump:
        bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump; bp.inputs['Distance'].default_value = 0.02
        l.new(no.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], b.inputs['Normal'])
    col = None
    if grime:
        g = n.new('ShaderNodeTexNoise'); g.inputs['Scale'].default_value = scale * 0.22; g.inputs['Detail'].default_value = 10; g.inputs['Roughness'].default_value = 0.7
        l.new(mp.outputs[0], g.inputs['Vector'])
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = 0.42; r.inputs['From Max'].default_value = 0.72; r.inputs['To Max'].default_value = grime
        l.new(g.outputs[0], r.inputs[0])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = lin(color); mx.inputs[7].default_value = tuple(v * 0.22 for v in lin(color)[:3]) + (1,)
        l.new(r.outputs[0], mx.inputs[0]); col = mx.outputs[2]; l.new(col, b.inputs['Base Color'])
    if edge:
        bv = n.new('ShaderNodeBevel'); bv.samples = 6; bv.inputs[0].default_value = 0.025
        dt = n.new('ShaderNodeVectorMath'); dt.operation = 'DOT_PRODUCT'; l.new(bv.outputs[0], dt.inputs[0]); l.new(geo.outputs['Normal'], dt.inputs[1])
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = 0.985; r.inputs['From Max'].default_value = 0.9
        l.new(dt.outputs['Value'], r.inputs[0])
        k = n.new('ShaderNodeMath'); k.operation = 'MULTIPLY'; l.new(r.outputs[0], k.inputs[0])
        r2 = n.new('ShaderNodeMapRange'); r2.inputs['From Min'].default_value = 0.42; r2.inputs['From Max'].default_value = 0.56; l.new(no.outputs[0], r2.inputs[0]); l.new(r2.outputs[0], k.inputs[1])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = lin(color); mx.inputs[7].default_value = lin(edge)
        if col: l.new(col, mx.inputs[6])
        l.new(k.outputs[0], mx.inputs[0]); l.new(mx.outputs[2], b.inputs['Base Color'])
    MATS[name] = m
    return m


def floor_mat():
    """The drive: dark worn concrete after rain, standing water in its low spots, cut into slabs."""
    m = bpy.data.materials.new('floor'); m.use_nodes = True
    t = m.node_tree; n, l = t.nodes, t.links; b = n['Principled BSDF']
    geo = n.new('ShaderNodeNewGeometry')
    big = n.new('ShaderNodeTexNoise'); big.inputs['Scale'].default_value = 0.42; big.inputs['Detail'].default_value = 5; big.inputs['Roughness'].default_value = 0.55; big.inputs['Distortion'].default_value = 0.5
    fine = n.new('ShaderNodeTexNoise'); fine.inputs['Scale'].default_value = 14; fine.inputs['Detail'].default_value = 9; fine.inputs['Roughness'].default_value = 0.7
    for x in (big, fine): l.new(geo.outputs['Position'], x.inputs['Vector'])
    wet = n.new('ShaderNodeMapRange'); wet.inputs['From Min'].default_value = 0.47; wet.inputs['From Max'].default_value = 0.56; wet.interpolation_type = 'SMOOTHSTEP'
    l.new(big.outputs[0], wet.inputs[0])
    ro = n.new('ShaderNodeMapRange'); ro.inputs['To Min'].default_value = 0.34; ro.inputs['To Max'].default_value = 0.05; l.new(wet.outputs[0], ro.inputs[0]); l.new(ro.outputs[0], b.inputs['Roughness'])
    cr = n.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].color = lin('#23262e'); cr.color_ramp.elements[1].color = lin('#4d515c'); cr.color_ramp.elements[0].position = 0.3; cr.color_ramp.elements[1].position = 0.75
    l.new(fine.outputs[0], cr.inputs[0])
    dk = n.new('ShaderNodeMix'); dk.data_type = 'RGBA'; dk.inputs[7].default_value = lin('#12141a'); l.new(wet.outputs[0], dk.inputs[0]); l.new(cr.outputs[0], dk.inputs[6]); l.new(dk.outputs[2], b.inputs['Base Color'])
    bp = n.new('ShaderNodeBump'); bp.inputs['Distance'].default_value = 0.012
    inv = n.new('ShaderNodeMath'); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 0.7; l.new(wet.outputs[0], inv.inputs[1]); l.new(inv.outputs[0], bp.inputs['Strength'])
    l.new(fine.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], b.inputs['Normal'])
    b.inputs['Specular IOR Level'].default_value = 0.7
    return m


def finish(o, m, bevel=0.0, seg=3, smooth=True):
    o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
        o.modifiers.new('n', 'WEIGHTED_NORMAL').keep_sharp = False
    return o


def box(x, y, z, w, d, h, m, bevel=0.02, rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z)); o = bpy.context.object
    o.scale = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if rot: o.rotation_euler = rot
    return finish(o, m, bevel)


def cyl(x, y, z, r, h, m, axis='z', bevel=0.01, v=48, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=h, location=(x, y, z))
    else: bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r2, depth=h, location=(x, y, z))
    o = bpy.context.object
    if axis == 'y': o.rotation_euler = (math.pi / 2, 0, 0)
    if axis == 'x': o.rotation_euler = (0, math.pi / 2, 0)
    return finish(o, m, bevel, 2)


def torus(x, y, z, r, t, m, axis='z', sx=1.0):
    bpy.ops.mesh.primitive_torus_add(location=(x, y, z), major_radius=r, minor_radius=t, major_segments=72, minor_segments=18); o = bpy.context.object
    if axis == 'y': o.rotation_euler = (math.pi / 2, 0, 0)
    if axis == 'x': o.rotation_euler = (0, math.pi / 2, 0)
    o.scale = (1, 1, sx)
    return finish(o, m)


def tube(points, r, m, cyclic=False):
    c = bpy.data.curves.new('t', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 5; c.resolution_u = 16
    s = c.splines.new('NURBS'); s.points.add(len(points) - 1)
    for p, q in zip(s.points, points): p.co = (*q, 1)
    s.use_endpoint_u = not cyclic; s.use_cyclic_u = cyclic; s.order_u = 3
    o = bpy.data.objects.new('t', c); S.collection.objects.link(o); c.materials.append(m)
    return o


def mesh(verts, faces, m, bevel=0.0, smooth=False):
    d = bpy.data.meshes.new('m'); d.from_pydata(verts, [], faces); d.update()
    o = bpy.data.objects.new('m', d); S.collection.objects.link(o)
    return finish(o, m, bevel, 2, smooth)


def area(x, y, z, sx, sy, power, color, to, spread=math.pi):
    d = bpy.data.lights.new('a', 'AREA'); d.shape = 'RECTANGLE'; d.size, d.size_y, d.energy, d.color, d.spread = sx, sy, power, lin(color)[:3], spread
    o = bpy.data.objects.new('a', d); S.collection.objects.link(o); o.location = (x, y, z)
    o.rotation_euler = (Vector(to) - Vector((x, y, z))).to_track_quat('-Z', 'Y').to_euler()
    o.visible_camera = False
    return o


def spot(x, y, z, power, color, to, angle=70, blend=0.8, r=0.08):
    d = bpy.data.lights.new('s', 'SPOT'); d.energy, d.color, d.spot_size, d.spot_blend, d.shadow_soft_size = power, lin(color)[:3], math.radians(angle), blend, r
    o = bpy.data.objects.new('s', d); S.collection.objects.link(o); o.location = (x, y, z)
    o.rotation_euler = (Vector(to) - Vector((x, y, z))).to_track_quat('-Z', 'Y').to_euler()
    return o


def shoot(name, w, h, ortho=None, wide=None, at=(0, -16, 0), look=(0, 0, 0)):
    c = bpy.data.cameras.new('c'); o = bpy.data.objects.new('c', c); S.collection.objects.link(o); S.camera = o
    o.location = at; o.rotation_euler = (Vector(look) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
    c.clip_end = 200
    c.sensor_fit = 'HORIZONTAL'
    if ortho: c.type = 'ORTHO'; c.ortho_scale = ortho; 
    else: c.sensor_width = 36; c.lens = 36 * (Vector(look) - Vector(at)).length / wide
    S.render.resolution_x, S.render.resolution_y = round(w * SCALE), round(h * SCALE)
    S.render.filepath = f'{out}/{name}.png'
    bpy.ops.render.render(write_still=True)


# ---- What it's all made of ----
CLAD = mat('clad', '#4d5566', 0.35, 0.38, wear=0.14, bump=0.05, scale=5, grime=0.5, stretch=(1, 1, 0.3))
CONC = mat('conc', '#4b505e', 0, 0.8, wear=0.12, bump=0.5, scale=7, grime=0.55)
FRAME = mat('frame', '#59647f', 0.6, 0.36, wear=0.16, bump=0.08, scale=9, edge='#c3cbdd', grime=0.4)
DARK = mat('dark', '#14171f', 0.6, 0.42, wear=0.1, scale=9, edge='#7a8296')
STEEL = mat('steel', '#a4abb8', 1, 0.28, wear=0.13, bump=0.04, scale=12)
CHROME = mat('chrome', '#d9dde6', 1, 0.12, wear=0.05, scale=12)
YELLOW = mat('yellow', '#e8a50e', 0.1, 0.42, wear=0.15, scale=8, edge='#3a3d45', grime=0.5, coat=0.3)
BLACKP = mat('blackp', '#101218', 0.1, 0.45, wear=0.12, scale=8, edge='#6d7382', grime=0.3)
RED = mat('red', '#a90f16', 0.25, 0.3, wear=0.08, scale=6, edge='#c9ccd4', grime=0.35, coat=0.8)
RUBBER = mat('rubber', '#15161a', 0, 0.72, wear=0.12, bump=0.12, scale=16)
ORANGE = mat('orange', '#ee4a09', 0, 0.48, wear=0.1, scale=9, grime=0.3)
WHITEP = mat('whitep', '#d8dbe2', 0, 0.5, wear=0.1, scale=9, grime=0.4)
GREEN = mat('green', '#1d5a45', 0.3, 0.38, wear=0.12, scale=6, edge='#aab1bd', grime=0.5, coat=0.4)
BLUE = mat('blue', '#17407c', 0.3, 0.34, wear=0.1, scale=6, edge='#b9c0cc', grime=0.4, coat=0.5)
BOARD = mat('board', '#05070c', 0.2, 0.16, wear=0.04, scale=8, coat=1)
BULB = mat('bulb', '#6b5f50', 0, 0.12, coat=1)
GLASS = mat('lampglass', '#2a3040', 0, 0.2, coat=1)
WARM = mat('warm', '#ffd9a0', emit=14)
PALE = mat('pale', '#c4c8d0', 0.7, 0.36, wear=0.07, bump=0.02, scale=22, edge='#ffffff', grime=0.22)
PALER = mat('paler', '#a2a7b2', 0.7, 0.42, wear=0.07, bump=0.02, scale=22, grime=0.25)


def wheel(x, y, z, r=0.62, wide=0.36, axis='y', rim=CHROME, lean=0.0, spin=0.0):
    """A tyre on its rim, facing you (axis y) or lying down (z)."""
    e = bpy.data.objects.new('wheel', None); S.collection.objects.link(e)
    before = set(S.collection.objects)
    # tyre: a turned profile, grooves cut in the tread
    prof = [(0.60, -0.5), (0.72, -0.53), (0.88, -0.52), (0.965, -0.44)]
    for g in (-0.26, 0.0, 0.26): prof += [(1.0, g - 0.075), (0.955, g - 0.06), (0.955, g + 0.06), (1.0, g + 0.075)]
    prof += [(0.965, 0.44), (0.88, 0.52), (0.72, 0.53), (0.60, 0.5)]
    N = 96; v = []; f = []
    for i in range(N):
        a = i / N * math.tau
        for pr, pw in prof:
            k = pr if not (pr > 0.99 and i % 4 == 0) else 0.965
            v.append((math.cos(a) * k * r, pw * wide, math.sin(a) * k * r))
    P = len(prof)
    for i in range(N):
        for j in range(P - 1): f.append((i * P + j, i * P + j + 1, (i + 1) % N * P + j + 1, (i + 1) % N * P + j))
    mesh(v, f, RUBBER, smooth=True)
    torus(0, -0.40 * wide, 0, 0.61 * r, 0.035 * r, rim, 'y')
    cyl(0, 0.1 * wide, 0, 0.6 * r, wide * 0.7, DARK, 'y')
    cyl(0, -0.36 * wide, 0, 0.13 * r, 0.10 * r, rim, 'y', 0.01)
    for i in range(5):
        for s in (-1, 1):
            a = i / 5 * math.tau + s * 0.17 + spin
            b = box(math.cos(a) * 0.35 * r, -0.33 * wide, math.sin(a) * 0.35 * r, 0.52 * r, 0.05, 0.085 * r, rim, 0.012, (0, -a + s * 0.12, 0))
        a = i / 5 * math.tau + spin
        cyl(math.cos(a) * 0.075 * r, -0.44 * wide, math.sin(a) * 0.075 * r, 0.016 * r, 0.04, DARK, 'y', 0)
    for o in set(S.collection.objects) - before: o.parent = e
    e.location = (x, y, z)
    e.rotation_euler = (math.pi / 2 if axis == 'z' else lean, 0, spin if axis == 'z' else 0) if axis == 'z' else (lean, 0, 0)
    if axis == 'z': e.rotation_euler = (-math.pi / 2, 0, spin)
    return e


def cone(x, y, z=-2.1, k=1.0, tip=None):
    box(x, y, z + 0.03 * k, 0.62 * k, 0.62 * k, 0.06 * k, ORANGE, 0.02)
    cyl(x, y, z + 0.42 * k, 0.22 * k, 0.74 * k, ORANGE, r2=0.045 * k)
    for a, h, r in ((0.36, 0.15, 0.162), (0.58, 0.09, 0.106)):
        cyl(x, y, z + a * k + 0.05 * k, r * k + 0.008, h * k, WHITEP, r2=(r - h * 0.235) * k + 0.008, bevel=0)


def chest(x, y, w=1.5, h=1.55, d=0.85, z=-2.1):
    box(x, y, z + 0.16 + h / 2, w, d, h, RED, 0.035)
    rows = [0.2, 0.2, 0.26, 0.32, 0.38]; k = (h - 0.12) / (sum(rows) + 0.04 * len(rows)); top = z + 0.16 + h - 0.06
    for r in rows:
        r *= k
        box(x, y - d / 2 - 0.015, top - r / 2, w - 0.12, 0.05, r, RED, 0.018)
        box(x, y - d / 2 - 0.07, top - 0.05, w - 0.3, 0.05, 0.035, CHROME, 0.012)
        top -= r + 0.04 * k
    box(x, y, z + 0.19 + h, w + 0.06, d + 0.06, 0.07, BLACKP, 0.02)
    for s in (-1, 1):
        cyl(x + s * (w / 2 - 0.2), y - d / 2 + 0.15, z + 0.09, 0.09, 0.07, RUBBER, 'x')
        tube([(x + s * (w / 2 + 0.01), y - 0.25, z + h * 0.75), (x + s * (w / 2 + 0.12), y - 0.25, z + h * 0.75), (x + s * (w / 2 + 0.12), y + 0.25, z + h * 0.75), (x + s * (w / 2 + 0.01), y + 0.25, z + h * 0.75)], 0.022, CHROME)
    return z + 0.225 + h


def can(x, y, z, m, k=1.0):
    box(x, y, z + 0.27 * k, 0.42 * k, 0.2 * k, 0.54 * k, m, 0.045)
    for s in (-1, 1): box(x, y - 0.105 * k, z + 0.27 * k, 0.4 * k, 0.018, 0.05 * k, m, 0.008, (0, s * 0.85, 0))
    tube([(x - 0.13 * k, y, z + 0.53 * k), (x - 0.13 * k, y, z + 0.64 * k), (x + 0.05 * k, y, z + 0.64 * k), (x + 0.05 * k, y, z + 0.53 * k)], 0.022 * k, m)
    cyl(x + 0.14 * k, y, z + 0.56 * k, 0.045 * k, 0.09 * k, BLACKP)


def drum(x, y, m, z=-2.1):
    cyl(x, y, z + 0.68, 0.43, 1.36, m, bevel=0.02, v=64)
    for h in (0.03, 0.45, 0.9, 1.34): torus(x, y, z + h, 0.432, 0.028, m)
    cyl(x, y, z + 1.33, 0.4, 0.02, DARK); cyl(x + 0.2, y - 0.1, z + 1.36, 0.06, 0.05, STEEL)


def bolt(x, y, z, r=0.05, m=STEEL):
    cyl(x, y, z, r * 1.5, 0.02, m, 'y', 0.004, 24); cyl(x, y - 0.03, z, r, 0.05, m, 'y', 0.008, 6)


def lights():
    # Three lamps over the sign, warm; a cold moon from the left; a long soft strip that draws the edges.
    area(-9, -13, 9, 6, 6, 950, '#a4bcff', (0, 0, 0))
    area(9, -8, 6, 1.2, 7, 620, '#c3d4ff', (3, 0, -1))
    area(0, -12, 0.5, 14, 2.0, 170, '#b4c8ff', (0, 0, -0.8))


if what == 'front':
    # Corrugated cladding over a concrete footing.
    hole = 3.2
    def ribs(x0, x1, z0, z1):
        v, f = [], []; x = x0; step = 0.44; prof = [(0, 0), (0.10, 0), (0.15, -0.09), (0.29, -0.09), (0.34, 0)]
        xs = []
        while x < x1:
            for px, py in prof:
                if x + px <= x1: xs.append((x + px, py))
            x += step
        for px, py in xs: v += [(px, py, z0), (px, py, z1)]
        for i in range(len(xs) - 1): f.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        o = mesh(v, f, CLAD, 0.012); return o
    ribs(-12, -hole, -1.05, 11); ribs(hole + 0.02, 12, -1.05, 11); ribs(-hole, hole, 2.1, 11)
    for z in (1.35, 4.4, 7.4):  # laps, with a row of fixings
        for x0, x1 in (((-12, -hole), (hole, 12)) if z < 2 else ((-12, 12),)):
            box((x0 + x1) / 2, -0.10, z, x1 - x0, 0.04, 0.10, FRAME, 0.012)
        for i in range(-27, 28):
            x = i * 0.44 + 0.22
            if z > 2 or abs(x) > hole + 0.5: bolt(x, -0.125, z, 0.024)
    for s in (-1, 1):
        x = s * (hole + 4.5)
        box(x, 0.0, -1.58, 9, 0.36, 1.06, CONC, 0.03)
        box(x, -0.03, -1.04, 9, 0.46, 0.07, FRAME, 0.015)
        for i in range(1, 5): box(s * (hole + i * 1.75), -0.185, -1.58, 0.03, 0.02, 1.04, DARK, 0)
    # The portal: posts and a lintel of heavy section, bolted; striped where the cars come close.
    for s in (-1, 1):
        x = s * (hole + 0.19)
        box(x, -0.10, 0.10, 0.36, 0.42, 4.4, FRAME, 0.03)
        box(x + s * 0.13, -0.34, 0.1, 0.10, 0.10, 4.4, FRAME, 0.02)
        box(x - s * 0.13, -0.34, 0.1, 0.10, 0.10, 4.4, FRAME, 0.02)
        for i in range(8):
            z = 1.95 - i * 0.36
            if z > -0.65: bolt(x, -0.325, z, 0.04)
        box(x, -0.36, -1.42, 0.44, 0.16, 1.30, BLACKP, 0.03)
        for i in range(4):
            z = -1.86 + i * 0.32
            v = [(x - 0.20, -0.446, z - 0.10), (x + 0.20, -0.446, z + 0.06), (x + 0.20, -0.446, z + 0.22), (x - 0.20, -0.446, z + 0.06)]
            mesh(v, [(0, 1, 2, 3)], YELLOW)
        box(x, -0.24, -2.04, 0.6, 0.66, 0.12, FRAME, 0.03)
        for q in (-0.2, 0.2): cyl(x + q, -0.48, -1.96, 0.04, 0.07, STEEL, v=6)
    box(0, -0.12, 2.24, 7.5, 0.46, 0.28, FRAME, 0.03)
    box(0, -0.02, 2.11, 6.42, 0.2, 0.05, RUBBER, 0.01)
    # The sign: a deep steel case, a black glass board, bulbs round it.
    box(0, -0.34, 2.62, 7.36, 0.44, 1.14, FRAME, 0.08)
    box(0, -0.56, 2.62, 7.16, 0.07, 0.96, DARK, 0.04)
    box(0, -0.60, 2.62, 6.62, 0.05, 0.52, BOARD, 0.04)
    # (Their places in the show, round the middle of the board; garage.mjs lights them there.)
    BULBS = [(310 + i * 38.8 - 640, s * 35.9) for s in (-1, 1) for i in range(18)] + [(-343.5, 0), (343.5, 0)]
    P = (16 - 0.635) / 16  # (nearer than the wall: drawn in, so it's seen where the show lights it)
    for bx, by in BULBS:
        X, Z = bx / 100 * P, 2.62 - by / 100 * P
        cyl(X, -0.60, Z, 0.062, 0.05, CHROME, 'y', 0.01, 24)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.05, location=(X, -0.635, Z), segments=20, ring_count=12); finish(bpy.context.object, BULB)
    for x in (-2.3, 0, 2.3):
        tube([(x, -0.1, 4.25), (x, -0.9, 4.45), (x, -1.45, 4.3), (x, -1.45, 3.95)], 0.045, DARK)
        cyl(x, -0.12, 4.25, 0.13, 0.06, FRAME, 'y')
        o = cyl(x, -1.45, 3.78, 0.36, 0.26, RED, r2=0.09); o.modifiers.new('s', 'SOLIDIFY').thickness = 0.01
        cyl(x, -1.45, 3.65, 0.30, 0.02, WARM)
        spot(x, -1.45, 3.6, 1300, '#ffc98a', (x, -0.2, 0.6), 130, 1.0, 0.25)
    for x in (-6.2, 6.2):  # and two more down the wall either side
        cyl(x, -0.3, 3.0, 0.16, 0.5, DARK); cyl(x, -0.3, 2.74, 0.13, 0.02, WARM); spot(x, -0.42, 2.7, 900, '#ffc98a', (x, -0.25, -2), 80, 1.0, 0.1)
    # The lamps' housings (their glass is lit, and caged, by the show).
    P = (16 - 0.42) / 16
    for s in (-1, 1):
        X, Z = s * 4.18 * P, 1.12 * P
        tube([(X, -0.16, 9), (X, -0.16, Z + 0.7)], 0.05, STEEL)
        for z in (3.4, 5.6): box(X, -0.14, z, 0.24, 0.1, 0.1, FRAME, 0.015)
        box(X, -0.19, Z, 0.56, 0.20, 1.12, FRAME, 0.09)
        box(X, -0.33, Z, 0.42, 0.14, 0.95, DARK, 0.07)
        box(X, -0.39, Z, 0.27, 0.08, 0.80, GLASS, 0.06)
        cyl(X, -0.2, Z + 0.62, 0.09, 0.2, DARK)
    # The fan's housing (it turns in the show).
    P = (16 - 0.3) / 16; X, Z = 5.44 * P, 1.08 * P
    for q in ((0, 0.58, 1.28, 0.12), (0, -0.58, 1.28, 0.12), (0.58, 0, 0.12, 1.28), (-0.58, 0, 0.12, 1.28)): box(X + q[0], -0.2, Z + q[1], q[2], 0.4, q[3], FRAME, 0.03)
    box(X, -0.13, Z, 1.1, 0.02, 1.1, mat('black', '#020204', 0, 1), 0)
    torus(X, -0.3, Z, 0.53, 0.05, STEEL, 'y')
    for a in (-1, 1):
        for c in (-1, 1): bolt(X + a * 0.55, -0.41, Z + c * 0.55, 0.035)
    # A downpipe, conduit and a junction box.
    tube([(-7.75, -0.3, 11), (-7.75, -0.3, -1.6), (-7.75, -0.55, -1.95)], 0.13, FRAME)
    for z in (-0.6, 2.5, 5.5): box(-7.75, -0.22, z, 0.42, 0.3, 0.1, FRAME, 0.02)
    tube([(4.32 * 0.97, -0.15, 0.4), (4.32 * 0.97, -0.15, -0.35), (4.7, -0.15, -0.35), (6.1, -0.15, -0.35)], 0.035, STEEL)
    box(6.35, -0.2, -0.3, 0.5, 0.24, 0.62, FRAME, 0.04); cyl(6.35, -0.34, -0.2, 0.09, 0.05, RED, 'y'); cyl(6.35, -0.34, -0.42, 0.06, 0.05, GREEN, 'y')
    # The drive, and the ramp over the sill.
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, -14.88, -2.1)); finish(bpy.context.object, floor_mat(), smooth=False)
    JOINT = mat('joint', '#07080b', 0, 0.9)
    for y in (-3.4, -7.0, -10.6): box(0, y, -2.099, 40, 0.035, 0.004, JOINT, 0)
    for x in (-7.2, -3.6, 0, 3.6, 7.2): box(x, -8, -2.099, 0.03, 16, 0.004, JOINT, 0)
    box(0, -0.42, -2.06, 6.34, 0.5, 0.08, BLACKP, 0.03)  # (between the posts' feet)
    x = -3.05
    while x < 2.8:
        mesh([(x, -0.66, -2.017), (x + 0.17, -0.66, -2.017), (x + 0.34, -0.2, -2.017), (x + 0.17, -0.2, -2.017)], [(0, 1, 2, 3)], YELLOW); x += 0.36
    # What stands about: wheels and a cone on the left, the tool chest, cans and drums on the right.
    for i, a in enumerate((0.2, 1.1, 2.0)): wheel(-4.75 + (0, 0.05, -0.04)[i], -1.15, -1.9 + i * 0.39, 0.66, 0.38, 'z', spin=a)
    wheel(-5.9, -1.35, -1.44, 0.66, 0.40, 'y', spin=0.35, lean=-0.10)
    top = chest(5.35, -0.95)
    can(5.05, -0.95, top, GREEN, 0.9)
    box(5.65, -0.95, top + 0.14, 0.62, 0.3, 0.26, BLUE, 0.04); tube([(5.45, -0.95, top + 0.27), (5.45, -0.95, top + 0.4), (5.85, -0.95, top + 0.4), (5.85, -0.95, top + 0.27)], 0.022, CHROME)
    cone(4.2, -1.6); drum(6.9, -0.85, BLUE); drum(7.75, -1.3, GREEN); can(6.45, -1.75, -2.1, RED, 1.1)
    drum(-6.95, -0.9, GREEN)
    # What the wet ground shows of the door, which isn't in this picture.
    p = box(0, 0.02, 0, 6.4, 0.02, 4.2, mat('proxy', '#6a7488', 0.6, 0.4), 0); p.visible_camera = False
    lights()
    shoot('front', 2002, 2048, wide=17.596)

if what == 'panel':
    BG.inputs[1].default_value = 0.5; BG.inputs[0].default_value = (0.5, 0.52, 0.56, 1)
    S.view_settings.look = 'AgX - Punchy'
    SEAL = mat('seal', '#17181c', 0, 0.6); IRON = mat('iron', '#3a3d44', 0.9, 0.35, wear=0.1)
    for row in range(4):
        Z = -(row - 1.5) * 0.85
        h = 0.84
        xs = [-3.2 + 6.4 * (c + 0.5) / 4 for c in range(4)]
        # The section: a frame round four sunk panels, a lip along its top.
        def bar(x, z, w, hh, y=0.0, m=PALE, bv=0.02): return box(x, y, Z + z, w, 0.12, hh, m, bv)
        bar(0, h / 2 - 0.075, 6.4, 0.15); bar(0, -h / 2 + 0.085, 6.4, 0.15)
        for x in (-3.13, -1.6, 0, 1.6, 3.13): bar(x, 0, 0.14 if abs(x) > 3 else 0.17 if row else 0.25, h - 0.24, 0.004, PALE, 0.02)
        box(0, 0.05, Z - h / 2 + 0.008, 6.4, 0.10, 0.02, SEAL, 0)
        for x in xs:
            if row == 0:
                for q in ((0, 0.25, 1.39, 0.07), (0, -0.24, 1.39, 0.07), (0.66, 0.005, 0.07, 0.56), (-0.66, 0.005, 0.07, 0.56)): box(x + q[0], -0.05, Z + q[1], q[2], 0.08, q[3], IRON, 0.02)
                box(x, -0.02, Z, 0.045, 0.05, 0.46, IRON, 0.01)
            else:
                box(x, 0.075, Z - 0.0, 1.5, 0.06, h - 0.2, PALER, 0)
                box(x, 0.02, Z, 1.18, 0.09, 0.36, PALE, 0.045)
                for q in (-0.09, 0, 0.09): box(x, -0.03, Z + q, 1.0, 0.03, 0.028, PALE, 0.013)
        for x in (-1.6, 0, 1.6):  # hinges
            box(x, -0.075, Z - h / 2 + 0.09, 0.2, 0.04, 0.17, IRON, 0.012)
            for a in (-0.055, 0.055): cyl(x + a, -0.10, Z - h / 2 + 0.11, 0.02, 0.03, STEEL, 'y', 0.004, 16)
        for x in (-3.13, 3.13):
            for z in (-0.24, 0, 0.24): cyl(x, -0.07, Z + z, 0.03, 0.03, STEEL, 'y', 0.008, 20)
        if row == 3:
            box(0, -0.09, Z + 0.0, 0.98, 0.06, 0.27, IRON, 0.05); box(-0.1, -0.12, Z + 0.01, 0.62, 0.02, 0.12, SEAL, 0.03)
            tube([(-0.36, -0.12, Z), (-0.36, -0.22, Z), (0.16, -0.22, Z), (0.16, -0.12, Z)], 0.03, CHROME); cyl(0.36, -0.13, Z, 0.07, 0.05, CHROME, 'y'); box(0.36, -0.16, Z, 0.015, 0.01, 0.06, SEAL, 0)
            box(0, -0.06, Z - h / 2 + 0.03, 6.4, 0.14, 0.07, SEAL, 0.02)
    area(0, -7, 6, 9, 3, 520, '#ffffff', (0, 0, 0)); area(-6, -5, 1, 2, 5, 130, '#ffffff', (0, 0, 0)); area(4, -9, -3, 8, 2, 60, '#ffffff', (0, 0, 0))
    shoot('panel', 2048, 1088, ortho=6.4, at=(0, -10, 0))

if what == 'bits':
    # Torn, crumpled scraps of the door, bare metal along the tears.
    BG.inputs[1].default_value = 0.45; BG.inputs[0].default_value = (0.5, 0.52, 0.56, 1); S.view_settings.look = 'AgX - Punchy'
    for c in range(4):
        cx, cz = (c % 2 - 0.5) * 2, (0.5 - c // 2) * 2
        ph = [R.uniform(0, 6) for _ in range(9)]
        N = 170; v = []; keep = []
        # (its outline: a torn polygon, long straight rips between a few points and a notch or two)
        n = (7, 8, 6, 7)[c]; way = sorted((i + R.uniform(-0.28, 0.28)) / n * math.tau for i in range(n)); far = [R.uniform(0.62, 0.95) if i % 3 else R.uniform(0.42, 0.6) for i in range(n)]
        pts = [(math.cos(a) * q, math.sin(a) * q) for a, q in zip(way, far)]
        def edge(a):
            a %= math.tau
            for i in range(n):
                (x1, z1), (x2, z2) = pts[i], pts[(i + 1) % n]; dx, dz = math.cos(a), math.sin(a); d = dx * (z2 - z1) - dz * (x2 - x1)
                if abs(d) < 1e-6: continue
                t = (x1 * (z2 - z1) - z1 * (x2 - x1)) / d; q = (x1 * dz - z1 * dx) / d
                if t > 0 and -1e-4 <= q <= 1.0001: return t
            return 0.5
        long = (1.0, 0.7, 1.0, 0.85)[c]; tall = (0.55, 1.0, 0.42, 0.9)[c]
        for j in range(N + 1):
            for i in range(N + 1):
                x, z = i / N * 2 - 1, j / N * 2 - 1
                a = math.atan2(z, x); r = math.hypot(x, z)
                e = edge(a) + 0.018 * math.sin(31 * a + ph[0]) + 0.012 * math.sin(57 * a + ph[1])
                y = 0.42 * abs(x * math.cos(ph[4]) + z * math.sin(ph[4]) + 0.12) + 0.30 * max(0, x * math.cos(ph[6]) + z * math.sin(ph[6]) - 0.1) + 0.16 * noise.noise(Vector((x * 1.6, z * 1.6, c * 5))) + 0.05 * noise.noise(Vector((x * 6, z * 6, c * 5)))
                y -= 0.35 * max(0, x * math.cos(ph[8]) + z * math.sin(ph[8]) - 0.25) ** 1.4  # (one side curled up)
                v.append((cx + x * long, y, cz + z * tall)); keep.append(r < e)
        f = [(j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i) for j in range(N) for i in range(N) if all(keep[q] for q in (j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i))]
        o = mesh(v, f, PALE); m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = 0.045; b = o.modifiers.new('b', 'BEVEL'); b.width = 0.008; b.segments = 2
        o.rotation_euler = (0, 0, 0)
    area(-3, -6, 6, 5, 3, 420, '#ffffff', (0, 0, 0)); area(5, -5, -1, 2, 4, 90, '#ffffff', (0, 0, 0))
    shoot('bits', 1024, 1024, ortho=4, at=(0, -10, 0))

if what == 'small':
    # The fan's blades, the guard over them, and a lamp's cage: three pictures side by side.
    lights(); area(0, -8, 6, 6, 3, 260, '#dfe8ff', (0, 0, 0))
    for i in range(5):
        a = i / 5 * math.tau
        v, f = [], []
        for j in range(9):
            r = 0.16 + j / 8 * 0.76
            for q in range(7):
                w = (q / 6 - 0.5) * (0.35 + 0.55 * j / 8)
                b = a + w * 0.9 / max(0.35, r) * 0.62 + 0.25 * j / 8
                v.append((-3 + math.cos(b) * r, (q / 6 - 0.5) * 0.34, math.sin(b) * r))
        for j in range(8):
            for q in range(6): f.append((j * 7 + q, j * 7 + q + 1, (j + 1) * 7 + q + 1, (j + 1) * 7 + q))
        o = mesh(v, f, STEEL, smooth=True); o.modifiers.new('s', 'SOLIDIFY').thickness = 0.025
    cyl(-3, -0.12, 0, 0.2, 0.3, RED, 'y', 0.04)
    for r in (0.24, 0.44, 0.64, 0.84): torus(0, -0.1 + 0.12 * (r - 0.2), 0, r, 0.016, CHROME, 'y')
    torus(0, 0, 0, 0.94, 0.045, FRAME, 'y')
    for i in range(8):
        a = i / 8 * math.tau; tube([(math.cos(a) * 0.1, -0.12, math.sin(a) * 0.1), (math.cos(a) * 0.5, -0.09, math.sin(a) * 0.5), (math.cos(a) * 0.92, -0.01, math.sin(a) * 0.92)], 0.016, CHROME)
    cyl(0, -0.13, 0, 0.13, 0.05, CHROME, 'y', 0.02)
    k = 2 / 84  # (the cage: 32 x 84)
    for y in (12, 32, 52, 72): tube([(3 - 14 * k, 0, 1 - y * k), (3 - 13 * k, -0.2, 1 - y * k), (3 + 13 * k, -0.2, 1 - y * k), (3 + 14 * k, 0, 1 - y * k)], 0.036, CHROME)
    tube([(3, 0, 0.94), (3, -0.24, 0.9), (3, -0.24, -0.9), (3, 0, -0.94)], 0.036, CHROME)
    shoot('small', 2304, 512, ortho=9, at=(0, -10, 0))

if what in ('rails', 'wreck'):
    lights(); area(0, -8, 5, 8, 3, 90, '#cfdcff', (0, 0, 0))
    broken = what == 'wreck'
    for s in (-1, 1):
        zs = [2.1 - i * 0.14 for i in range(31)]
        def off(z):
            if not broken: return 0
            return -s * (0.24 * math.exp(-((z - (0.1 if s < 0 else -0.6)) / 0.35) ** 2) + (0.35 * max(0, -1.2 - z) if s < 0 else 0))
        for dx in (-0.055, 0.055):
            tube([(s * 3.08 + dx + off(z), -0.02 - abs(off(z)) * 0.8, z) for z in zs], 0.028, STEEL)
        tube([(s * 3.08 + off(z), 0.05 - abs(off(z)) * 0.8, z) for z in zs], 0.06, DARK)
        for z in zs[2::4]: cyl(s * 3.08 + off(z), -0.05 - abs(off(z)) * 0.8, z, 0.028, 0.05, CHROME, 'y', 0.005, 16)
        box(s * 2.75, 0, 1.95, 0.13, 0.26, 0.32, FRAME, 0.03)
    cyl(0, 0, 1.95, 0.085, 5.8, STEEL, 'x')
    if not broken:
        tube([(-2.5 + i * 0.03125, 0.13 * math.cos(i * 0.9), 1.95 + 0.13 * math.sin(i * 0.9)) for i in range(161)], 0.022, DARK)
    else:
        for s in (-1, 1):  # what's left of the top section, curled where it tore
            v, f = [], []; N, M = 60, 24
            for j in range(M + 1):
                for i in range(N + 1):
                    x = i / N; edge = 0.40 + 0.55 * abs(((x * 2.3 + 0.2 * s) % 1) - 0.5) + 0.32 * abs(((x * 5.1 + 0.3) % 1) - 0.5) + 0.05 * math.sin(x * 47)
                    q = j / M * edge
                    v.append((s * (1.35 + 1.6 * x) , -0.12 - 0.5 * q * q + 0.05 * math.sin(x * 14 + q * 6), 1.88 - q - 0.12 * (1 - x)))
            f = [(j * (N + 1) + i, j * (N + 1) + i + 1, (j + 1) * (N + 1) + i + 1, (j + 1) * (N + 1) + i) for j in range(M) for i in range(N)]
            o = mesh(v, f, PALER, smooth=True); o.modifiers.new('s', 'SOLIDIFY').thickness = 0.05
    shoot(what, 1024, 672, ortho=6.4, at=(0, -10, 0))

if what == 'room':
    # Inside, for when the ride can't be shown.
    IN = mat('in', '#39415a', 0.1, 0.6, wear=0.1, bump=0.15, scale=6, grime=0.5)
    box(0, 6, 1, 14, 0.2, 8, IN, 0); box(-4.6, 3, 1, 0.2, 7, 8, IN, 0); box(4.6, 3, 1, 0.2, 7, 8, IN, 0)
    for i in range(-10, 11): box(i * 0.44, 5.86, 1, 0.16, 0.1, 8, IN, 0.03)
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -2.1)); finish(bpy.context.object, floor_mat(), smooth=False)
    chest(2.9, 4.6); drum(-3.4, 4.9, BLUE); cone(-1.7, 4.6)
    for i in range(3): wheel(-2.5, 4.4, -1.9 + i * 0.39, 0.66, 0.38, 'z', spin=i)
    box(0, 5.6, 0.9, 5, 0.6, 0.08, STEEL, 0.02)
    for i, m in enumerate((RED, BLUE, GREEN, WHITEP, YELLOW, RED, STEEL)): (can if i % 2 else (lambda x, y, z, m: cyl(x, y, z + 0.2, 0.14, 0.4, m)))(-2.0 + i * 0.66, 5.5, 0.94, m)
    for x in (-1.6, 1.6):
        cyl(x, 3.6, 2.0, 0.34, 0.2, DARK, r2=0.1); cyl(x, 3.6, 1.9, 0.28, 0.02, WARM); spot(x, 3.6, 1.85, 3200, '#ffd9a6', (x, 3.9, -2), 95, 1, 0.2)
    lights(); shoot('room', 1024, 672, wide=6.4)
