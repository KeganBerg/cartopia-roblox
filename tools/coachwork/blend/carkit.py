"""Car bodies modelled in Blender (Roblox only). Each car is a cage of stations and feature lines,
smoothed with real creases, then cut: lamps, intakes and vents are recesses in the body, not parts
laid on it. Run one car: python3 zenith.py <out.json>. Units and axes are the web game's: x across
(+x the car's left), y up, z forward; one game unit is about 2.9 m. Everything is drawn on +x and mirrored.
"""
import json, math, sys
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

V = Vector

class Car:
    def __init__(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.mats, self.objs, self.slot = [], [], None  # (slot: the garage mod that takes the place of what's drawn next)

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
            bpy.data.materials.new(name)
        return bpy.data.materials[name]

    def obj(self, bm, name='o', mats=(), smooth=True):
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me); bm.free()
        for m in mats: me.materials.append(self.mat(m))
        if smooth: me.shade_smooth()
        o = bpy.data.objects.new(name, me)
        if self.slot: o['slot'] = self.slot
        bpy.context.scene.collection.objects.link(o)
        return o

    def apply(self, o):
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        o.modifiers.clear(); old = o.data; o.data = me; bpy.data.meshes.remove(old)
        return o

    # A cage: rows[i][j] = (x, y, z) on +x, j running across to the centre line (x = 0 at an end is
    # welded). mat(i, j) names each face's part; lines {j: crease or fn(i)}, rings {i: crease or fn(j)}.
    def cage(self, rows, mat, lines={}, rings={}, level=2, caps=(None, None), name='body'):
        bm = bmesh.new()
        vs = {}
        def vert(p):
            k = tuple(round(c, 5) for c in p)
            if k not in vs: vs[k] = bm.verts.new(p)
            return vs[k]
        names = []
        def mi(n):
            if n not in names: names.append(n)
            return names.index(n)
        g = [[vert(p) for p in r] for r in rows]
        m = [[vert((-p[0], p[1], p[2])) for p in r] for r in rows]
        def face(vl, part):
            u = []
            for v in vl:
                if v not in u: u.append(v)
            if len(u) < 3: return
            try: f = bm.faces.new(u)
            except ValueError: return
            f.material_index = mi(part); f.smooth = True
        for i in range(len(rows) - 1):
            for j in range(len(rows[0]) - 1):
                p = mat(i, j)
                face([g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]], p)
                face([m[i][j], m[i][j + 1], m[i + 1][j + 1], m[i + 1][j]], p)
        for end, cap in ((0, caps[0]), (len(rows) - 1, caps[1])):
            if not cap: continue
            # (cap: the centre line's points, one for each j from 1 to n-2)
            n = len(rows[0])
            c = [g[end][0]] + [vert((0, y, z)) for y, z in cap['mid']] + [g[end][n - 1]]
            for j in range(n - 1):
                face([g[end][j], g[end][j + 1], c[j + 1], c[j]], cap['mat'])
                face([m[end][j], c[j], c[j + 1], m[end][j + 1]], cap['mat'])
        bm.normal_update()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        cr = bm.edges.layers.float.new('crease_edge')
        val = lambda t, k: t(k) if callable(t) else t
        for side in (g, m):
            for j, t in lines.items():
                for i in range(len(rows) - 1):
                    e = bm.edges.get((side[i][j], side[i + 1][j])) if side[i][j] is not side[i + 1][j] else None
                    if e: e[cr] = max(e[cr], val(t, i))
            for i, t in rings.items():
                for j in range(len(rows[0]) - 1):
                    e = bm.edges.get((side[i][j], side[i][j + 1])) if side[i][j] is not side[i][j + 1] else None
                    if e: e[cr] = max(e[cr], val(t, j))
        o = self.obj(bm, name, names)
        md = o.modifiers.new('s', 'SUBSURF'); md.levels = level; md.render_levels = level
        self.apply(o); self.objs.append(o)
        return o

    def tree(self, *objs):
        bm = bmesh.new()
        for o in objs: bm.from_mesh(o.data)
        t = BVHTree.FromBMesh(bm); bm.free()
        return t

    def skin(self, *objs): self.bvh = self.tree(*objs)

    # Where a ray from outside meets the skin. way: 'side' (z, y), 'top' (x, z), 'front' / 'back' (x, y).
    def hit(self, way, a, b):
        o, d = {'side': (V((2, b, a)), V((-1, 0, 0))), 'top': (V((a, 2, b)), V((0, -1, 0))),
                'front': (V((a, b, 2)), V((0, 0, -1))), 'back': (V((a, b, -2)), V((0, 0, 1)))}[way]
        p, n, *_ = self.bvh.ray_cast(o, d)
        return (p, n if n.dot(d) < 0 else -n) if p else None

    def _flat(self, poly, step):
        # A flat polygon cut into small triangles: [(u, v)], [(i, j, k)], and its outline's indices.
        bm = bmesh.new()
        pts = []
        for i, p in enumerate(poly):
            q = poly[(i + 1) % len(poly)]; n = max(1, math.ceil(math.dist(p, q) / step))
            pts += [(p[0] + (q[0] - p[0]) * t / n, p[1] + (q[1] - p[1]) * t / n) for t in range(n)]
        vs = [bm.verts.new((x, y, 0)) for x, y in pts]
        f = bm.faces.new(vs)
        bmesh.ops.triangulate(bm, faces=[f])
        for _ in range(3):
            long = [e for e in bm.edges if e.calc_length() > step * 1.7 and not e.is_boundary]
            if not long: break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
            bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.verts.index_update(); bm.verts.ensure_lookup_table()
        loop = []
        e = next(e for e in bm.edges if e.is_boundary); start = v = e.verts[0]
        while True:
            loop.append(v.index); v = e.other_vert(v)
            if v is start: break
            e = next(x for x in v.link_edges if x.is_boundary and x is not e)
        out = [(v.co.x, v.co.y) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], loop
        bm.free()
        return out

    def _project(self, way, pts):
        hits = [self.hit(way, *p) for p in pts]
        good = [h for h in hits if h]
        assert good, f'nothing under {way} {pts[0]}'
        return [h or min(((math.dist(p, q), g) for q, g in zip(pts, hits) if g), key=lambda t: t[0])[1] for p, h in zip(pts, hits)]

    def _both(self, bm, mirror):
        if mirror:
            geo = bm.verts[:] + bm.edges[:] + bm.faces[:]
            new = bmesh.ops.duplicate(bm, geom=geo)['geom']
            for v in new:
                if isinstance(v, bmesh.types.BMVert): v.co.x *= -1
            bmesh.ops.reverse_faces(bm, faces=[f for f in new if isinstance(f, bmesh.types.BMFace)])

    # A piece lying on the skin: `out` proud of it (below it if negative).
    def lay(self, way, poly, part, out=0.0015, step=0.03, mirror=True):
        pts, tris, _ = self._flat(poly, step)
        h = self._project(way, pts)
        bm = bmesh.new()
        vs = [bm.verts.new(p + n * out) for p, n in h]
        for t in tris:
            f = bm.faces.new([vs[i] for i in t])
            f.normal_update()
            if f.normal.dot(h[t[0]][1]) < 0: f.normal_flip()
        self._both(bm, mirror)
        o = self.obj(bm, 'lay', [part]); self.objs.append(o)
        return o

    # A recess cut into `o`: its floor `deep` under the skin in `part`, its walls in `wall`.
    def recess(self, o, way, poly, deep, part='black', wall='black', step=0.03, mirror=True, taper=0.0):
        pts, tris, loop = self._flat(poly, step)
        h = self._project(way, pts)
        d = {'side': V((-1, 0, 0)), 'top': V((0, -1, 0)), 'front': V((0, 0, -1)), 'back': V((0, 0, 1))}[way]
        c = sum((p for p, _ in h), V()) / len(h)
        bm = bmesh.new()
        top = [bm.verts.new(p - d * 0.02) for p, _ in h]
        bot = [bm.verts.new(p + d * deep + (c - p) * taper) for p, _ in h]
        for t in tris:
            f = bm.faces.new([top[i] for i in t]); f.material_index = 1
            f = bm.faces.new([bot[i] for i in reversed(t)]); f.material_index = 0
        for a, b in zip(loop, loop[1:] + loop[:1]):
            f = bm.faces.new([top[a], top[b], bot[b], bot[a]]); f.material_index = 1
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._both(bm, mirror)
        cut = self.obj(bm, 'cut', [part, wall], smooth=False)
        return self.cut(o, cut)

    def cut(self, o, cutter, op='DIFFERENCE'):
        md = o.modifiers.new('b', 'BOOLEAN'); md.object = cutter; md.operation = op; md.solver = 'EXACT'; md.material_mode = 'TRANSFER'
        self.apply(o); bpy.data.objects.remove(cutter)
        return o

    # A thin line along the skin through points, `w` wide.
    def line(self, way, pts, part='black', w=0.0034, out=0.0017, step=0.012, mirror=True):
        path = []
        for p, q in zip(pts, pts[1:]):
            n = max(1, math.ceil(math.dist(p, q) / step))
            path += [(p[0] + (q[0] - p[0]) * t / n, p[1] + (q[1] - p[1]) * t / n) for t in range(n)]
        path.append(pts[-1])
        h = self._project(way, path)
        bm = bmesh.new(); prev = None
        for i, (p, n) in enumerate(h):
            t = (h[min(i + 1, len(h) - 1)][0] - h[max(i - 1, 0)][0]).normalized(); s = t.cross(n).normalized() * (w / 2)
            cur = (bm.verts.new(p + n * out - s), bm.verts.new(p + n * out + s))
            if prev:
                f = bm.faces.new([prev[0], prev[1], cur[1], cur[0]]); f.normal_update()
                if f.normal.dot(n) < 0: f.normal_flip()
            prev = cur
        self._both(bm, mirror)
        o = self.obj(bm, 'line', [part]); self.objs.append(o)

    # A closed solid from an outline in one plane pushed along the other axis, edges bevelled.
    def prism(self, outline, axis, a, b, part, bevel=0.0, mirror=False, segs=1, turn=None):
        bm = bmesh.new()
        at = {'x': lambda u, v, t: (t, v, u), 'y': lambda u, v, t: (u, t, v), 'z': lambda u, v, t: (u, v, t)}[axis]
        A = [bm.verts.new(at(u, v, a)) for u, v in outline]; B = [bm.verts.new(at(u, v, b)) for u, v in outline]
        bm.faces.new(A); bm.faces.new(B[::-1])
        for i in range(len(A)): j = (i + 1) % len(A); bm.faces.new([A[i], B[i], B[j], A[j]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=segs, profile=0.5, affect='EDGES')
        if turn: bmesh.ops.transform(bm, matrix=turn, verts=bm.verts)
        self._both(bm, mirror)
        o = self.obj(bm, 'prism', [part]); self.objs.append(o)
        return o

    def block(self, p, s, part, bevel=0.002, mirror=True, segs=1):
        x, y, z = p; w, h, d = (c / 2 for c in s)
        return self.prism([(x - w, y - h), (x + w, y - h), (x + w, y + h), (x - w, y + h)], 'z', z - d, z + d, part, min(bevel, w * 0.9, h * 0.9, d * 0.9), mirror, segs)

    # A round bar through points.
    def bar(self, pts, r, part, seg=6, mirror=True, flat=1.0):
        bm = bmesh.new(); prev = None; pts = [V(p) for p in pts]
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = t.cross(V((0, 1, 0)) if abs(t.y) < 0.9 else V((1, 0, 0))).normalized(); b = t.cross(a)
            ring = [bm.verts.new(p + a * math.cos(k / seg * math.tau) * r + b * math.sin(k / seg * math.tau) * r * flat) for k in range(seg)]
            if prev:
                for k in range(seg): bm.faces.new([prev[k], prev[(k + 1) % seg], ring[(k + 1) % seg], ring[k]])
            else: bm.faces.new(ring[::-1])
            prev = ring
        bm.faces.new(prev); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._both(bm, mirror)
        o = self.obj(bm, 'bar', [part]); self.objs.append(o)

    def tube(self, c, r, l, part, inner=None, seg=18, mirror=True, axis='z', ahead=False):
        # A pipe or ring pointing along an axis, its middle filled with `inner` a little way in.
        x, y, z = c; bm = bmesh.new()
        # (It opens backwards, or `ahead`.)
        d = -1 if ahead else 1
        prof = [(r * 0.8, d * l * -0.15, 1), (r * 0.8, d * -l / 2, 0), (r, d * -l / 2, 0), (r, d * l / 2, 0)]
        at = (lambda a, rr, t: (x + math.cos(a) * rr, y + math.sin(a) * rr, z + t)) if axis == 'z' else (lambda a, rr, t: (x + t, y + math.sin(a) * rr, z + math.cos(a) * rr))
        rings = [[bm.verts.new(at(k / seg * math.tau, rr, t)) for k in range(seg)] for rr, t, _ in prof]
        for p, q in zip(rings, rings[1:]):
            for k in range(seg): bm.faces.new([p[k], p[(k + 1) % seg], q[(k + 1) % seg], q[k]])
        f = bm.faces.new(rings[0]); f.material_index = 1; bm.faces.new(rings[-1][::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._both(bm, mirror)
        o = self.obj(bm, 'tube', [part, inner or 'black']); self.objs.append(o)

    # The sills' ends, closed off behind each wheel opening.
    def flaps(self, wz, R, x0, x1, y0, y1):
        for s in (1, -1): self.block(((x0 + x1) / 2, (y0 + y1) / 2, s * (wz - R * 1.08 - 0.006)), (x1 - x0, y1 - y0, 0.006), 'black', 0.001)

    def save(self, out, sharp=30, meta=None):
        parts, tris = {}, {}
        for o in self.objs:
            me = o.data
            bm = bmesh.new(); bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00005)
            bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.00005)
            if len(bm.faces) > 300: bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.2), verts=bm.verts, edges=bm.edges, delimit={'MATERIAL', 'SHARP'})
            bmesh.ops.triangulate(bm, faces=bm.faces)
            for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(sharp) and e.link_faces[0].material_index == e.link_faces[1].material_index
            for f in bm.faces: f.smooth = True
            bm.to_mesh(me); bm.free()
            nor = me.corner_normals
            for p in me.polygons:
                name = me.materials[p.material_index].name if me.materials else 'paint'
                if name == 'none': continue
                if o.get('slot'): name += '@' + o['slot']
                q = parts.setdefault(name, {'p': [], 'n': []})
                tris[name] = tris.get(name, 0) + 1
                for li in p.loop_indices:
                    q['p'] += [round(c, 5) for c in me.vertices[me.loops[li].vertex_index].co]
                    q['n'] += [round(c, 3) for c in nor[li].vector]
        json.dump({'parts': parts, **(meta or {})}, open(out, 'w'), separators=(',', ':'))
        print(out, sum(tris.values()), tris)
