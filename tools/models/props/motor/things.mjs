// What else stands in the Velora Motor Museum, drawn as Kegan approved it (its plan's pictures): the dome
// and the wheel window, ropes and frames, the light hall's sculptures, Big Six (the giant engine), the
// crash lab's dummies. Each has its front to +z and its foot at y = 0 (or its middle at the origin, where
// it says so). Anything that moves by itself is a thing of its own.

import { T, ball, both, box, brass, chrome, clear, copper, dark, glow, group, lamp, loft, look, matte, paint, put, rod, round, steel, tube } from './kit.mjs'

const CREAM = '#f3e9d6'
const TEAL = '#1f6f73'
const HALF = Math.PI / 2
const thing = (draw) => () => {
  const g = group(null)
  draw(g)
  return g
}
const at = (g, x, y, z, ry = 0) => {
  const k = new T.Group()
  k.position.set(x, y, z)
  k.rotation.y = ry
  g.add(k)
  return k
}
const ring = (r, thick, l, x, y, z, g, n = 48) => put(new T.TorusGeometry(r, thick, 8, n), l, x, y, z, g)
const flatRing = (...a) => {
  const m = ring(...a)
  m.rotation.x = HALF
  return m
}

// ---------------------------------------------------------------------------------------------
// The building.

// The rotunda's dome: DOME_R across its foot from the middle, DOME_H tall.
const DOME_R = 42
const DOME_H = 26
const onDome = (a, t, out = 0) => [Math.sin(a) * (DOME_R + out) * Math.cos(t), Math.sin(t) * (DOME_H + out), Math.cos(a) * (DOME_R + out) * Math.cos(t)]
const dome = thing((g) => {
  const glass = put(new T.SphereGeometry(DOME_R, 40, 12, 0, Math.PI * 2, 0, HALF), { ...both(clear()), c: '#ffe2ae', t: 0.6 }, 0, 0, 0, g)
  glass.scale.y = DOME_H / DOME_R
  for (let i = 0; i < 20; i++) {
    const a = (i / 20) * Math.PI * 2
    put(tube(Array.from({ length: 9 }, (_, k) => onDome(a, (k / 8) * 1.46, 0.2)), 0.42, 16, 6), brass(), 0, 0, 0, g)
  }
  for (const t of [0.02, 0.45, 0.85, 1.2]) flatRing((DOME_R + 0.2) * Math.cos(t), 0.5, brass(), 0, Math.sin(t) * DOME_H, 0, g)
  put(new T.CylinderGeometry(4, 5, 2.4, 24), brass(), 0, DOME_H + 0.6, 0, g)
  put(new T.CylinderGeometry(0.3, 0.7, 9, 10), brass(), 0, DOME_H + 6, 0, g)
  put(ball(1.5), brass(), 0, DOME_H + 11, 0, g)
})

// The drum under the dome, DRUM_H tall from its foot: a ring of bays, a lit window in every other one, seen
// from inside and out; and the square ceiling it rises through, 92 by 92, its underside at y = 0.
const DRUM_H = 26
const drum = thing((g) => {
  const n = 20, r = DOME_R + 0.6, wide = 2 * (r + 1) * Math.tan(Math.PI / n)
  for (let i = 0; i < n; i++) {
    const k = at(g, 0, 0, 0, (i / n) * Math.PI * 2)
    if (i % 2) box(wide, DRUM_H, 2, matte(CREAM), 0, DRUM_H / 2, r, k)
    else {
      for (const [h, y] of [[5, 2.5], [5, DRUM_H - 2.5]]) box(wide, h, 2, matte(CREAM), 0, y, r, k)
      for (const q of [-1, 1]) box((wide - 7) / 2, DRUM_H - 10, 2, matte(CREAM), (q * (wide + 7)) / 4, DRUM_H / 2, r, k)
      box(7, DRUM_H - 10, 0.3, glow('#ffdc9c'), 0, DRUM_H / 2, r, k)
      for (const q of [-1, 1]) for (const z of [r - 0.6, r + 0.6]) {
        box(0.5, DRUM_H - 10, 0.5, brass(), q * 3.4, DRUM_H / 2, z, k)
        box(7, 0.4, 0.4, brass(), 0, DRUM_H / 2 + q * 3, z, k)
      }
    }
    for (const y of [1.2, 23.4, 25]) box(wide + 0.2, 0.9, 2.8, matte(TEAL), 0, y, r, k)
    box(wide + 0.3, 1.4, 3.6, matte(CREAM), 0, DRUM_H + 0.4, r, k)
  }
})
const oculus = thing((g) => {
  const flat = new T.Shape()
  for (const [i, [x, y]] of [[-46, -46], [46, -46], [46, 46], [-46, 46]].entries()) flat[i ? 'lineTo' : 'moveTo'](x, y)
  const hole = new T.Path()
  hole.absarc(0, 0, DOME_R - 0.6, 0, Math.PI * 2, true)
  flat.holes.push(hole)
  put(new T.ExtrudeGeometry(flat, { depth: 1.4, bevelEnabled: false, curveSegments: 40 }), matte(CREAM), 0, 1.4, 0, g, HALF)
  flatRing(DOME_R - 0.6, 0.6, brass(), 0, 0.1, 0, g, 60)
})

// A floor's darker squares: every other tile of a floor w by d, tiles of `size`, lying flat about the middle.
const checks = (w, d, size, c) => thing((g) => {
  const pos = [], idx = []
  const nx = Math.round(w / size), nz = Math.round(d / size), sx = w / nx, sz = d / nz
  for (let i = 0; i < nx; i++) for (let j = i % 2; j < nz; j += 2) {
    const x = -w / 2 + i * sx, z = -d / 2 + j * sz, v = pos.length / 3
    pos.push(x, 0, z, x, 0, z + sz, x + sx, 0, z + sz, x + sx, 0, z)
    idx.push(v, v + 1, v + 2, v, v + 2, v + 3)
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  geo.setIndex(idx)
  geo.computeVertexNormals()
  put(geo, matte(c), 0, 0, 0, g)
})
// The sunburst in the rotunda's floor, 37 from its middle, lying flat.
const medallion = thing((g) => {
  const flat = (geo, l, y) => put(geo, l, 0, y, 0, g, -HALF)
  flat(new T.CircleGeometry(35, 64), matte('#2a1b3d'), 0)
  for (const [a, b] of [[34.4, 35.6], [17.4, 18.2]]) flat(new T.RingGeometry(a, b, 64), matte('#d9a441'), 0.04)
  const ray = (a, half, r0, r1, l) => {
    const p = (t, r) => [Math.sin(t) * r, 0, Math.cos(t) * r]
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute([...p(a - half, r0), ...p(a + half, r0), ...p(a, r1)], 3))
    geo.setIndex([0, 2, 1])
    geo.computeVertexNormals()
    put(geo, l, 0, 0.04, 0, g)
  }
  for (let i = 0; i < 17; i++) {
    const a = (i / 17) * Math.PI * 2
    ray(a, 0.13, 18.4, 33.4, matte('#d9a441'))
    ray(a + Math.PI / 17, 0.07, 20, 30, matte('#8f3a5a'))
  }
})

// The wall's corners over a round-topped window: 14 wide, 7 tall, 1 deep, its foot at y = 0.
const spandrel = thing((g) => {
  const w = WINDOW_W / 2, s = new T.Shape()
  s.moveTo(-w, 0)
  s.absarc(0, 0, w, Math.PI, 0, true)
  s.lineTo(w, w)
  s.lineTo(-w, w)
  put(new T.ExtrudeGeometry(s, { depth: 1, bevelEnabled: false, curveSegments: 16 }), matte(CREAM), 0, 0, -0.5, g)
})

// A round window like a wheel, about its own middle, 24 across.
const wheelwindow = thing((g) => {
  put(rod(12.4, 2.4, 48), matte('#d8c8ae'), 0, 0, -1, g, HALF)
  put(rod(10.6, 0.6, 48), glow('#ffc772'), 0, 0, 0.3, g, HALF)
  ring(11, 1.1, brass(), 0, 0, 0.7, g)
  ring(3, 0.8, brass(), 0, 0, 0.9, g, 28)
  put(rod(1.5, 1.4, 20), brass(), 0, 0, 0.8, g, HALF)
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    put(rod(0.35, 8, 8), brass(), Math.sin(a) * 7, Math.cos(a) * 7, 0.8, g, 0, 0, -a)
  }
})

// A tall window with a round top, WINDOW_W wide and 26 tall, seen from either side: its brass, and its glass.
const WINDOW_W = 14
const archwindow = thing((g) => {
  const w = WINDOW_W / 2, straight = 26 - w
  const pane0 = new T.Shape()
  pane0.moveTo(-w, 0)
  pane0.lineTo(w, 0)
  pane0.lineTo(w, straight)
  pane0.absarc(0, straight, w, 0, Math.PI)
  pane0.lineTo(-w, 0)
  put(new T.ExtrudeGeometry(pane0, { depth: 0.3, bevelEnabled: false, curveSegments: 14 }), { ...clear(), c: '#cfe4ee', t: 0.55 }, 0, 0, -0.15, group(g, 'glass'))
  const f = brass()
  for (const x of [-w, w]) box(0.9, straight, 1.4, f, x, straight / 2, 0, g)
  for (const x of [-w / 3, w / 3]) box(0.36, straight + 5.6, 0.8, f, x, (straight + 5.6) / 2, 0, g)
  for (const y of [0.4, 6.6, 13, straight]) box(WINDOW_W, y < 1 ? 0.9 : 0.36, y < 1 ? 1.8 : 0.8, f, 0, y, 0, g)
  put(new T.TorusGeometry(w, 0.5, 8, 24, Math.PI), f, 0, straight, 0, g)
})

// A fluted column, 24 tall, brass at its head and foot.
const column = thing((g) => {
  const stone = matte(CREAM)
  put(new T.CylinderGeometry(1.75, 2, 20.6, 20), stone, 0, 12, 0, g)
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    put(new T.CylinderGeometry(0.24, 0.28, 19, 6), matte('#e2d5bd'), Math.sin(a) * 1.85, 12, Math.cos(a) * 1.85, g)
  }
  put(new T.CylinderGeometry(2.5, 2.7, 1.8, 24), brass(), 0, 0.9, 0, g)
  put(new T.CylinderGeometry(2.9, 1.9, 2, 24), brass(), 0, 23, 0, g)
  flatRing(2, 0.26, brass(), 0, 20.8, 0, g, 24)
})

// A flag out from its pole (its pole's edge at the origin), rippling.
const flag = thing((g) => {
  const geo = new T.PlaneGeometry(14, 8, 18, 2)
  const p = geo.attributes.position
  for (let i = 0; i < p.count; i++) p.setZ(i, Math.sin(p.getX(i) * 0.75) * 0.9 * ((p.getX(i) + 7) / 14))
  geo.computeVertexNormals()
  put(geo, both(matte('#b3283f')), 7, 0, 0, g)
  const band = geo.clone()
  band.scale(1, 0.16, 1)
  put(band, both(matte('#e8b84c')), 7, -2.6, 0.05, g)
  put(band, both(matte('#e8b84c')), 7, -2.6, -0.05, g)
})

// A clipped ball of leaves: tufts set close all over it, in two greens.
const bush = (r, x, y, z, g) => {
  put(ball(r, 22), matte('#2f6b4a'), x, y, z, g)
  const n = Math.round(15 * r * r), up = new T.Vector3(0, 1, 0)
  for (let i = 0; i < n; i++) {
    const h = 1 - (2 * (i + 0.5)) / n, w = Math.sqrt(1 - h * h), a = i * 2.39996
    const out = new T.Vector3(w * Math.cos(a), h, w * Math.sin(a))
    const m = put(new T.SphereGeometry(0.5, 7, 3, 0, Math.PI * 2, 0, HALF), matte(i % 3 ? '#3b7f56' : '#4c9468'), x + out.x * r * 0.97, y + out.y * r * 0.97, z + out.z * r * 0.97, g)
    // (No two the same size, or lying quite the same way.)
    const k = 1 + 0.28 * Math.sin(i * 5.7)
    m.scale.set(k, 0.75 * k, 0.8 * k)
    m.quaternion.setFromUnitVectors(up, out.add(new T.Vector3(Math.sin(i * 3.1), Math.sin(i * 7.3), Math.sin(i * 4.7)).multiplyScalar(0.3)).normalize())
  }
}
// A clipped tree in a teal tub.
const topiary = thing((g) => {
  put(new T.CylinderGeometry(2.7, 2.1, 3.6, 24), matte(TEAL), 0, 1.8, 0, g)
  flatRing(2.7, 0.26, brass(), 0, 3.6, 0, g, 28)
  flatRing(2.15, 0.2, brass(), 0, 0.3, 0, g, 28)
  put(rod(2.5, 0.2, 24), matte('#4a3626'), 0, 3.6, 0, g)
  put(new T.CylinderGeometry(0.3, 0.42, 5, 8), matte('#6b4a2e'), 0, 5.6, 0, g)
  for (let i = 0; i < 3; i++) bush(2.7 - i * 0.66, 0, 8.6 + i * 3.5, 0, g)
})

// A bed of clipped bushes, 16 long, in a cream trough.
const hedge = thing((g) => {
  put(round(16, 1.5, 4, 0.25), matte('#d8c8ae'), 0, 0.75, 0, g)
  put(round(16.3, 0.35, 4.3, 0.12), matte(TEAL), 0, 1.5, 0, g)
  for (let i = 0; i < 7; i++) bush(1.6 + 0.22 * Math.sin(i * 2.3), -6.4 + i * 2.13, 2.3, 0.25 * Math.sin(i * 1.9), g)
})

// The two letters V M in brass, 5 tall, about their middle.
const monogram = thing((g) => {
  const bar = (x1, y1, x2, y2) => put(new T.BoxGeometry(0.75, Math.hypot(x2 - x1, y2 - y1) + 0.6, 0.6), brass(), (x1 + x2) / 2, (y1 + y2) / 2, 0, g, 0, 0, Math.atan2(x1 - x2, y2 - y1))
  bar(-3.8, 2.2, -2.2, -2.2)
  bar(-2.2, -2.2, -0.6, 2.2)
  bar(0.7, -2.2, 0.7, 2.2)
  bar(0.7, 2.2, 2.3, -0.4)
  bar(2.3, -0.4, 3.9, 2.2)
  bar(3.9, 2.2, 3.9, -2.2)
})

// ---------------------------------------------------------------------------------------------
// The halls' fittings.

// An old petrol pump, 9 tall: something to hide behind.
const pump = thing((g) => {
  const p = paint('#b3283f')
  put(round(3.4, 0.6, 3, 0.2), dark(), 0, 0.3, 0, g)
  put(round(2.8, 5.4, 2.4, 0.5), p, 0, 3.2, 0, g)
  put(round(3.1, 0.5, 2.7, 0.2), chrome(), 0, 5.9, 0, g)
  put(rod(1.15, 0.5, 26), chrome(), 0, 4.5, 1.1, g, HALF)
  put(rod(0.95, 0.2, 26), matte('#fff4dc'), 0, 4.5, 1.32, g, HALF)
  // The dial: twelve marks round it, a hand and its brass middle.
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    const long = i % 3 === 0
    box(0.07, long ? 0.24 : 0.14, 0.05, dark(), Math.sin(a) * 0.74, 4.5 + Math.cos(a) * 0.74, 1.43, g).rotation.z = -a
  }
  box(0.1, 0.72, 0.05, matte('#c0304e'), 0.17, 4.78, 1.47, g).rotation.z = -0.54
  put(rod(0.13, 0.12, 14), brass(), 0, 4.5, 1.47, g, HALF)
  // The price drums: three little windows in a chrome frame, over a cream plate with a stripe.
  put(round(1.9, 1.7, 0.1, 0.05), chrome(), 0, 2.3, 1.2, g)
  put(round(1.7, 1.5, 0.1, 0.05), matte(CREAM), 0, 2.3, 1.24, g)
  for (const x of [-0.5, 0, 0.5]) {
    put(round(0.42, 0.52, 0.08, 0.03), dark(), x, 2.62, 1.29, g)
    box(0.16, 0.05, 0.04, matte(CREAM), x, 2.62, 1.34, g)
  }
  box(1.7, 0.2, 0.05, p, 0, 1.96, 1.29, g)
  put(new T.CylinderGeometry(0.4, 0.6, 0.6, 14), chrome(), 0, 6.4, 0, g)
  put(rod(1.35, 0.8, 30), glow('#ffe6b0'), 0, 7.9, 0, g, HALF)
  // Its sign, on both faces: a red band and a drop of petrol on it.
  for (const q of [-1, 1]) {
    ring(1.0, 0.07, p, 0, 7.9, q * 0.41, g, 30)
    const drop = new T.Shape()
    drop.moveTo(0, 0.68)
    drop.bezierCurveTo(0.12, 0.36, 0.46, 0.08, 0.46, -0.2)
    drop.absarc(0, -0.2, 0.46, 0, -Math.PI, true)
    drop.bezierCurveTo(-0.46, 0.08, -0.12, 0.36, 0, 0.68)
    const at = new T.ExtrudeGeometry(drop, { depth: 0.07, bevelEnabled: false, curveSegments: 14 })
    at.translate(0, 0, -0.035)
    put(at, p, 0, 7.92, q * 0.42, g)
  }
  ring(1.36, 0.16, chrome(), 0, 7.9, 0.4, g, 30)
  ring(1.36, 0.16, chrome(), 0, 7.9, -0.4, g, 30)
  put(tube([[1.5, 4.4, 0], [2.3, 3.4, 0.2], [2.2, 1.4, 0.3], [1.7, 1.6, 0.6], [1.6, 3.4, 0.7]], 0.16, 16, 7), dark(), 0, 0, 0, g)
  put(round(0.35, 1.5, 0.35, 0.1), chrome(), 1.6, 3.9, 0.7, g)
})

// The ropes round a plinth, open at the front (ROPE_R from its middle).
const ROPE_R = 13.6
const ropes = thing((g) => {
  const n = 9, gap = 1.0
  const spots = Array.from({ length: n + 1 }, (_, i) => {
    const a = gap / 2 + (i / n) * (Math.PI * 2 - gap)
    return [Math.sin(a) * ROPE_R, Math.cos(a) * ROPE_R]
  })
  spots.forEach(([x, z], i) => {
    put(rod(0.15, 3.1, 8), brass(), x, 1.6, z, g)
    put(ball(0.32, 10), brass(), x, 3.3, z, g)
    put(new T.CylinderGeometry(0.7, 0.85, 0.24, 16), brass(), x, 0.12, z, g)
    if (!i) return
    const [u, w] = spots[i - 1]
    put(tube([[x, 2.95, z], [(x * 3 + u) / 4, 2.3, (z * 3 + w) / 4], [(x + u) / 2, 2.05, (z + w) / 2], [(x + u * 3) / 4, 2.3, (z + w * 3) / 4], [u, 2.95, w]], 0.17, 10, 7), matte('#a01f3c'), 0, 0, 0, g)
  })
})
// A plinth's brass edges (the drum itself is a plain part, to stand on).
const plinthrim = thing((g) => {
  flatRing(11.5, 0.24, brass(), 0, 1.85, 0, g, 60)
  flatRing(11.75, 0.2, brass(), 0, 0.22, 0, g, 60)
})
// A ring of light on the floor, 10 across from its middle to its edge (at night, where to stand or drive).
const glowring = thing((g) => {
  const band = [[8.6, 0], [10, 0], [9.85, 0.3], [8.75, 0.3], [8.6, 0]].map((p) => new T.Vector2(...p))
  put(new T.LatheGeometry(band, 64), glow('#ffffff'), 0, 0, 0, g)
})
// The shadow of a car on the light hall's screen, nose to +x, in three: nose, cabin, tail, each about the
// middle it turns round (6.5 over the road), and a softer edge behind it.
const TOP = [[-22, 3.4], [-22.2, 6], [-20.6, 8.4], [-15, 9.7], [-11.6, 11.2], [-7.4, 14.2], [-2.4, 15.7], [2.6, 15], [7.2, 11.4], [9.6, 10.2], [16, 9.2], [20.4, 7.4], [22, 4.8], [21.8, 3.4]]
const shadowOf = (middle) => thing((g) => {
  const curve = new T.CatmullRomCurve3(TOP.map(([x, y]) => new T.Vector3(x, y, 0)), false, 'centripetal').getPoints(160)
  const top = (x) => {
    let best = 3
    for (let i = 1; i < curve.length; i++) {
      const [p, q] = [curve[i - 1], curve[i]]
      if ((p.x <= x && q.x >= x) || (q.x <= x && p.x >= x)) best = Math.max(best, p.y + ((q.y - p.y) * (x - p.x)) / (q.x - p.x || 1))
    }
    return best
  }
  const foot = (x) => {
    let y = 2.5
    for (const w of [-13.4, 13.6]) if (Math.abs(x - w) < 3.7) y = Math.min(y, 3.7 - Math.sqrt(3.7 ** 2 - (x - w) ** 2))
    return y
  }
  for (const [soft, l] of [[0, matte('#33202c')], [0.8, matte('#6b4a4a')]]) {
    const a = Math.max(-22.15, middle - 7.3), b = Math.min(21.95, middle + 7.3 + (middle > 0 ? 1 : 0))
    const xs = Array.from({ length: 41 }, (_, i) => a + ((b - a) * i) / 40)
    // (Softer only round the car's own outline, not where it's cut in three.)
    const out = (x) => x - middle + (middle > 0 ? soft * Math.max(0, (x - middle) / 7.3) : middle < 0 ? soft * Math.min(0, (x - middle) / 7.3) : 0)
    const s = new T.Shape([...xs.map((x) => new T.Vector2(out(x), foot(x) - 6.5 - soft * 0.6)), ...xs.reverse().map((x) => new T.Vector2(out(x), top(x) - 6.5 + soft))])
    put(new T.ExtrudeGeometry(s, { depth: 0.04, bevelEnabled: false }), l, 0, 0, soft ? -0.05 : 0, g)
  }
})
// A picture's gilt frame, 14 by 11, about its middle, with its lamp and its name plate.
const frame = thing((g) => {
  for (const q of [-1, 1]) {
    put(round(1, 11, 0.9, 0.3), brass(), q * 6.5, 0, 0, g)
    put(round(14, 1, 0.9, 0.3), brass(), 0, q * 5, 0, g)
    put(rod(0.1, 1.3, 6), brass(), q * 2, 5.9, 0.6, g, 0.8)
  }
  put(rod(0.3, 5.6, 10), brass(), 0, 6.3, 1, g, 0, 0, HALF)
  put(round(2.6, 0.8, 0.2, 0.05), brass(), 0, -6.4, 0, g)
})
const bench = thing((g) => {
  for (let i = 0; i < 4; i++) put(round(9, 0.36, 0.76, 0.1), matte('#7a4a2a'), 0, 2.3, i * 0.9 - 1.35, g)
  for (const q of [-1, 1]) {
    put(round(0.5, 2.1, 0.5, 0.12), brass(), q * 3.6, 1.05, 1.1, g)
    put(round(0.5, 2.1, 0.5, 0.12), brass(), q * 3.6, 1.05, -1.1, g)
    put(round(0.4, 0.4, 3, 0.12), brass(), q * 3.6, 1.95, 0, g)
  }
})
// A hanging lamp: its cup at the origin (the ceiling), its bowl 8 below.
const pendant = thing((g) => {
  put(rod(0.14, 7, 6), brass(), 0, -3.5, 0, g)
  put(new T.CylinderGeometry(0.5, 1, 0.6, 14), brass(), 0, -0.3, 0, g)
  put(new T.CylinderGeometry(3, 3.7, 1, 28), brass(), 0, -7.2, 0, g)
  put(new T.SphereGeometry(3, 24, 8, 0, Math.PI * 2, HALF, HALF), glow('#ffe0a4'), 0, -7.6, 0, g).scale.y = 0.5
  flatRing(3.6, 0.22, brass(), 0, -7.7, 0, g, 28)
})
// A theatre lamp on its yoke, looking out (+z) and down: its can's middle at the origin, the bar it hangs
// from 1.75 up.
const stagelamp = thing((g) => {
  const iron = look('#2b2e38', 'Metal'), k = at(g, 0, 0, 0)
  k.rotation.x = HALF + 0.6
  put(new T.CylinderGeometry(1.25, 1.05, 2.3, 32), iron, 0, 0.1, 0, k)
  put(new T.SphereGeometry(1.05, 32, 8, 0, Math.PI * 2, HALF, HALF), iron, 0, -1.05, 0, k).scale.y = 0.6
  for (let i = 0; i < 3; i++) flatRing(1.12 + i * 0.05, 0.1, iron, 0, -0.75 + i * 0.32, 0, k, 32)
  flatRing(1.3, 0.14, brass(), 0, 1.25, 0, k, 36)
  put(new T.SphereGeometry(1.2, 32, 6, 0, Math.PI * 2, 0, HALF), glow('#ffd9a0'), 0, 1.2, 0, k).scale.y = 0.22
  put(tube([[-1.55, 0, 0], [-1.6, 0.8, 0], [-1.3, 1.35, 0], [0, 1.45, 0], [1.3, 1.35, 0], [1.6, 0.8, 0], [1.55, 0, 0]], 0.13, 36, 8), iron, 0, 0, 0, g)
  for (const q of [-1, 1]) put(rod(0.3, 0.55, 18), brass(), q * 1.5, 0, 0, g, 0, 0, HALF)
  put(round(0.6, 0.7, 0.8, 0.12), iron, 0, 1.75, 0, g)
})
// The Ring Gallery's round corner, its middle at the origin and its walls in +x and +z (shared/MotorHalls
// `lining` has the straight walls' measures): one smooth curve, with no joints to show,
// its ends let a little way into the straight walls.
const OVER = 0.01
const bend = (R, floor, ceil) => thing((g) => {
  const sheet = (r, y0, y1, l) => put(new T.CylinderGeometry(r, r, y1 - y0, 40, 1, true, -OVER, HALF + 2 * OVER), both(l), 0, (y0 + y1) / 2, 0, g)
  const ledge = (r0, r1, y, l) => put(new T.RingGeometry(r0, r1, 40, 1, -OVER, HALF + 2 * OVER), both(l), 0, y, 0, g, HALF)
  const rail = floor + 9
  sheet(R - 2, rail, ceil, matte('#6b3b50'))
  sheet(R - 2.3, floor, rail, matte('#e6d9c4'))
  sheet(R - 2.5, rail, rail + 0.5, brass())
  for (const y of [rail, rail + 0.5]) ledge(R - 2.5, R - 2, y, brass())
  sheet(R - 2.49, floor, floor + 0.93, matte('#2a1b34'))
  ledge(R - 2.49, R - 2.3, floor + 0.93, matte('#2a1b34'))
})
// The gallery floor's brass line round a corner, about the bend's middle.
const linebend = (r) => thing((g) => put(new T.RingGeometry(r - 0.2, r + 0.2, 48, 1, 0, HALF), both(matte('#d9a441')), 0, 0, 0, g, HALF))
// A fan of glass on a wall, about its middle.
const sconce = thing((g) => {
  put(new T.CylinderGeometry(1.5, 0.5, 2.6, 16, 1, false, -HALF, Math.PI), { ...glow('#ffcf8a') }, 0, 0.3, 0, g)
  put(new T.CylinderGeometry(0.75, 0.3, 1.1, 12, 1, false, -HALF, Math.PI), brass(), 0, -1.4, 0, g)
  for (const q of [-1, 0, 1]) box(0.12, 2.8, 0.12, brass(), q * 0.8, 0.3, 1.02 - Math.abs(q) * 0.42, g)
})
// The clock over the front doors (client/MotorMuseum turns its hands), about its middle.
const clock = thing((g) => {
  put(rod(4.6, 1, 40), brass(), 0, 0, 0, g, HALF)
  put(rod(4, 0.3, 36), matte('#fff4dc'), 0, 0, 0.5, g, HALF)
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2
    box(i % 3 ? 0.2 : 0.36, i % 3 ? 0.6 : 0.95, 0.1, dark(), Math.sin(a) * 3.3, Math.cos(a) * 3.3, 0.7, g).rotation.z = -a
  }
})
// What's on the ticket desk: the till, a bell, racks of postcards.
const till = thing((g) => {
  put(round(3.6, 2.2, 2.8, 0.4), paint('#2f6b5a'), 0, 1.1, 0, g)
  put(round(3, 1.4, 0.8, 0.3), paint('#2f6b5a'), 0, 2.7, -0.8, g)
  put(round(2.4, 0.8, 0.1, 0.05), matte('#fff4dc'), 0, 2.8, -0.36, g)
  for (let i = 0; i < 12; i++) put(rod(0.22, 0.3, 10), brass(), -1.1 + (i % 4) * 0.74, 1.5 - Math.floor(i / 4) * 0.55, 1.45, g, HALF)
  put(rod(0.12, 1.2, 8), brass(), 2, 1.4, 0, g, 0, 0, HALF)
  put(ball(0.3, 10), brass(), 2.6, 1.4, 0, g)
})
const bell = thing((g) => {
  put(new T.SphereGeometry(0.75, 18, 7, 0, Math.PI * 2, 0, HALF), brass(), 0, 0.25, 0, g)
  put(rod(0.95, 0.22, 20), dark(), 0, 0.11, 0, g)
  put(ball(0.14, 8), brass(), 0, 1.08, 0, g)
})
const postcards = thing((g) => {
  const cols = ['#e2574c', '#4bb3c4', '#e2a12d', '#6fae5a']
  put(rod(0.12, 5, 8), brass(), 0, 2.5, 0, g)
  put(new T.CylinderGeometry(1.1, 1.3, 0.3, 18), brass(), 0, 0.15, 0, g)
  for (let i = 0; i < 12; i++) {
    const a = ((i % 4) / 4) * Math.PI * 2
    put(round(1.3, 1, 0.08, 0.03), matte(cols[(i + Math.floor(i / 4)) % 4]), Math.sin(a) * 0.75, 1.4 + Math.floor(i / 4) * 1.35, Math.cos(a) * 0.75, g, -0.15, a)
  }
})
// A length of heavy curtain, 10 wide and 28 tall, in folds.
const curtain = thing((g) => {
  for (let i = 0; i < 4; i++) put(new T.CylinderGeometry(1.35, 1.5, 28, 14), matte('#7a1f34'), -3.8 + i * 2.5, 14, 0, g)
  put(rod(0.35, 11, 8), brass(), 0, 28.2, 0.6, g, 0, 0, HALF)
  put(round(10.4, 0.6, 3.4, 0.2), brass(), 0, 8, 0, g)
})

// ---------------------------------------------------------------------------------------------
// The light hall's three sculptures, made of car parts: each turns about the origin on its own stand.

const sculpture1 = thing((g) => {
  for (let i = 0; i < 3; i++) put(new T.TorusGeometry(3.4 - i * 0.3, 0.55, 10, 36), i === 1 ? copper() : chrome(), (i - 1) * 1.8, 5.5 + i * 1.2, (i - 1) * 0.9, g, 0, 0.5 + i * 0.5)
  box(1, 7, 1, chrome(), 0, 3.4, 0, g)
  loft([[-5, 0.4, 8, 8.6, 0], [-1, 1, 8, 10.4, 0], [3, 0.8, 8, 9.6, 0], [5, 0.2, 8, 8.4, 0]], copper(), g)
})
const sculpture2 = thing((g) => {
  loft([[-6, 1.2, 6, 6.6, 0.2], [-3, 2, 6, 9.6, 0.25], [1.5, 2, 6, 9.2, 0.25], [6, 1, 6, 6.4, 0.2]], chrome(), g)
  box(1.1, 6, 1.1, copper(), 0, 3, 0, g)
  put(new T.TorusGeometry(2.6, 0.4, 10, 32), copper(), 0, 12, 0, g)
  for (let i = 0; i < 5; i++) {
    const a = (i / 5) * Math.PI * 2
    put(rod(0.25, 2.4, 8), chrome(), Math.sin(a) * 1.3, 12 + Math.cos(a) * 1.3, 0, g, 0, 0, -a)
  }
})
const sculpture3 = thing((g) => {
  for (let i = 0; i < 4; i++) put(rod(0.55, 9 - i, 12), i % 2 ? copper() : chrome(), -3 + i * 2, 5, 0, g, 0, 0, 0.35)
  put(new T.TorusGeometry(3.2, 0.7, 12, 36), chrome(), 0, 9.6, 0, g, 0.4, 0.3)
  put(ball(1.5), copper(), 0, 9.6, 0, g)
})

// ---------------------------------------------------------------------------------------------
// Big Six, the giant engine: six cylinders cut open to the front, his face over them. Drawn at the plan's
// size and made SIX of it; shared/MotorHalls places what moves by SIX too.

const SIX = 0.62
const red = () => paint('#b3402c')
const six = (draw) => thing((g) => {
  const k = new T.Group()
  k.scale.setScalar(SIX)
  g.add(k)
  draw(k)
})
// Half his moustache: a pipe that swells beside his nose and curls up to a round tip.
const handlebar = (q) => {
  const curve = new T.CatmullRomCurve3([[0.4, 81, 21], [7, 79.2, 23.4], [16, 78.8, 24], [24, 80.8, 23], [29.5, 85.5, 22], [31, 91, 21.4]].map(([x, y, z]) => new T.Vector3(q * x, y, z)))
  const n = 40, k = 18, geo = new T.TubeGeometry(curve, n, 1, k), p = geo.attributes.position, mid = new T.Vector3(), v = new T.Vector3()
  for (let i = 0; i <= n; i++) {
    const t = i / n
    const r = Math.max(0.02, Math.min(1, t / 0.03, (1 - t) / 0.02) ** 0.5) * (t < 0.35 ? 1.3 + 0.8 * Math.sin((t / 0.35) * HALF) : 0.45 + 1.65 * Math.cos(((t - 0.35) / 0.65) * HALF))
    curve.getPointAt(t, mid)
    for (let j = 0; j <= k; j++) {
      const at = i * (k + 1) + j
      v.fromBufferAttribute(p, at).sub(mid).multiplyScalar(r).add(mid)
      p.setXYZ(at, v.x, v.y, v.z)
    }
  }
  geo.computeVertexNormals()
  return geo
}
const bigsix = six((g) => {
  box(136, 6, 34, steel(), 0, 5, 0, g)
  box(136, 8, 10, red(), 0, 12, -16, g)
  box(136, 52, 5, red(), 0, 42, -18, g)
  for (let i = 0; i < 6; i++) {
    const x = -55 + i * 22
    put(new T.CylinderGeometry(9.8, 9.8, 44, 28, 1, true, HALF, Math.PI), both(steel()), x, 47, -1, g)
    box(2.6, 48, 14, red(), x + 11, 45, -10, g)
    if (!i) box(2.6, 48, 14, red(), x - 11, 45, -10, g)
    put(rod(2.6, 11, 18), copper(), x + 11, 20, -1, g, 0, 0, HALF)
    put(new T.CylinderGeometry(1.4, 1.4, 5, 14), matte('#f4efe4'), x, 80, 0, g)
    put(new T.CylinderGeometry(1.9, 1.9, 1.6, 6), copper(), x, 78, 0, g)
    // (Its lead, pushed well down over the plug.)
    put(rod(1.1, 3, 14), dark(), x, 83, 0, g)
    put(tube([[x, 83.5, 0], [x + 0.6, 88, -2], [x + 1.4, 92, -10], [x * 0.6, 95, -20]], 0.7, 24, 12), dark(), 0, 0, 0, g)
  }
  for (const [r, x] of [[17, -73], [13, -75.4]]) put(rod(r, 4, 44), steel(), x, 24, -1, g, 0, 0, HALF)
  for (let i = 0; i < 22; i++) {
    const a = (i / 22) * Math.PI * 2
    put(new T.BoxGeometry(4, 2.4, 2.2), steel(), -73, 24 + Math.cos(a) * 17.6, -1 + Math.sin(a) * 17.6, g, a)
  }
  // His head: a ribbed cover, bolts along its edge, the name plate, a moustache of brass pipes.
  loft([[-71, 16, 69, 76, 0.05], [-70, 17, 68.6, 77.4, 0.08], [70, 17, 68.6, 77.4, 0.08], [71, 16, 69, 76, 0.05]], red(), g, { e: 6, n: 8 })
  for (let i = 0; i < 15; i++) put(round(1.6, 1.4, 30, 0.5), red(), -63 + i * 9, 78, 0, g)
  for (let i = 0; i < 18; i++) put(new T.CylinderGeometry(1, 1, 1, 6), brass(), -66 + i * 7.76, 70.4, 17.4, g, HALF)
  put(round(34, 6.4, 1.6, 0.6), dark(), 0, 73, 17.6, g)
  put(round(36, 7.8, 1, 0.45), brass(), 0, 73, 17.1, g)
  for (const q of [-1, 1]) {
    put(handlebar(q), brass(), 0, 0, 0, g)
    put(rod(1.5, 9, 18), chrome(), q * 12.5, 80, 11, g)
  }
  for (const y of [9, 11.6]) put(rod(0.8, 136, 10), copper(), 0, y, 19, g, 0, 0, HALF)
  // His eyes, awake and asleep: a car's lamps, their lids down when he sleeps.
  const awake = group(g, 'eyes'), asleep = group(g, 'shut')
  for (const q of [-1, 1]) {
    // (Leaning out over his moustache and looking down, so he can be seen from the floor.)
    const e = at(awake, q * 12.5, 90, 14, -HALF), z = at(asleep, q * 12.5, 90, 14, -HALF)
    e.rotation.x = z.rotation.x = 0.45
    lamp(e, 0, 0, 0, 9.2, glow('#ffe2a0'))
    put(ball(3.8, 30), matte('#1a100a'), 6.2, -0.9, q * 0.8, e).scale.x = 0.4
    put(new T.SphereGeometry(9.9, 40, 12, 0, Math.PI * 2, 0, 0.95), both(red()), -0.6, 0, 0, e, q * 0.24, 0, -0.6)
    lamp(z, 0, 0, 0, 9.2, red())
    put(tube(Array.from({ length: 13 }, (_, i) => {
      const u = (i / 12 - 0.5) * 2.2, y = -0.28 - 0.1 * Math.cos(u), w = Math.sin(u) * 0.82
      return [1.4 + 9.2 * 0.9 * 0.68 * Math.sqrt(1 - y * y - w * w), y * 8.3, w * 8.3]
    }), 0.42, 30, 8), dark(), 0, 0, 0, z)
  }
})
// One of his pistons (its top at the origin), the rod under it (its small end at the origin, 24 long) and a
// crank throw (its shaft's middle at the origin).
const piston = six((g) => {
  put(rod(9, 9, 36), chrome(), 0, -4.5, 0, g)
  for (const y of [-3.3, -1.7]) flatRing(9.02, 0.28, dark(), 0, y, 0, g, 36)
})
const conrod = six((g) => {
  put(round(3.6, 24, 2.2, 0.6), steel(), 0, -12, 0, g)
  put(rod(3.6, 4.4, 24), copper(), 0, -24, 0, g, 0, 0, HALF)
})
const throwOf = six((g) => {
  for (const q of [-1, 1]) {
    put(new T.CylinderGeometry(8, 8, 2.2, 30, 1, false, 0, Math.PI * 1.1), steel(), q * 4, 0, 0, g, 0, 0, HALF)
    box(2.2, 10, 4, steel(), q * 4, 4, 0, g)
  }
})
// A valve on the front of his head, to step on: its cap's top at the origin.
const valve = thing((g) => {
  put(new T.CylinderGeometry(3.1, 2.7, 0.9, 28), brass(), 0, -0.45, 0, g)
  put(rod(0.7, 7, 12), chrome(), 0, -4.2, 0, g)
  for (let i = 0; i < 6; i++) flatRing(1.35, 0.2, steel(), 0, -2 - i * 0.8, 0, g, 18)
})
const gauge = thing((g) => {
  put(rod(2.5, 1, 32), brass(), 0, 0, 0, g, HALF)
  put(rod(2.1, 0.3, 32), matte('#fff4dc'), 0, 0, 0.45, g, HALF)
  for (let i = 0; i < 9; i++) {
    const a = -2.2 + i * 0.55
    box(0.14, 0.44, 0.08, dark(), Math.sin(a) * 1.7, Math.cos(a) * 1.7, 0.64, g).rotation.z = -a
  }
  box(0.18, 1.7, 0.08, matte('#c0304e'), 0.45, 0.55, 0.7, g).rotation.z = -0.7
})
const gear = (r, n, l) => thing((g) => {
  ring(r * 0.82, r * 0.16, l, 0, 0, 0, g, 40)
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2
    box(r * 0.16, r * 0.24, r * 0.26, l, Math.sin(a) * r, Math.cos(a) * r, 0, g).rotation.z = -a
  }
  for (let i = 0; i < 5; i++) {
    const a = (i / 5) * Math.PI * 2
    box(r * 0.14, r * 0.8, r * 0.12, l, Math.sin(a) * r * 0.4, Math.cos(a) * r * 0.4, 0, g).rotation.z = -a
  }
  put(rod(r * 0.2, r * 0.4, 20), brass(), 0, 0, 0, g, HALF)
})

// ---------------------------------------------------------------------------------------------
// The crash lab.

// The Bumps, crash test dummies, each about 6.4 tall: [hand and elbow, knee and foot] for each side.
const DUMMY = 1.05
const POSES = {
  stand: [[1.6, 3.1, 0.1], [1.5, 1.9, 0.4], [-1.6, 3.1, 0.1], [-1.5, 1.9, 0.4], [0.55, 1.2, 0.1], [0.55, 0.32, 0], [-0.55, 1.2, 0.1], [-0.55, 0.32, 0]],
  reach: [[1.5, 3.9, 1.2], [1.1, 4.3, 2.5], [-1.5, 3.5, 1], [-1.1, 3.9, 2.4], [0.6, 1.3, 0.6], [0.6, 0.32, 0.3], [-0.5, 1.2, -0.3], [-0.5, 0.36, -1.2]],
  wave: [[1.9, 4.6, 0.2], [1.7, 5.9, 0.4], [-1.6, 3.1, 0.1], [-1.3, 2, 0.6], [0.55, 1.2, 0.1], [0.55, 0.32, 0], [-0.6, 1.2, 0.3], [-0.7, 0.32, 0.5]],
  creep: [[1.4, 3.4, 1.1], [0.9, 4.4, 1.9], [-1.4, 3.4, 1.1], [-0.9, 4.4, 1.9], [0.6, 1.5, 1], [0.6, 0.32, 1.1], [-0.6, 1.1, -0.5], [-0.6, 0.4, -1.5]],
}
const dummy = (pose) => thing((g) => {
  const k = new T.Group()
  k.scale.setScalar(DUMMY)
  g.add(k)
  const skin = matte('#f0b429'), joint = matte('#2a2f38')
  const limb = (a, b, r) => {
    const from = new T.Vector3(...a), to = new T.Vector3(...b), d = to.clone().sub(from)
    const m = put(new T.CapsuleGeometry(r, Math.max(0.1, d.length() - r), 8, 22), skin, 0, 0, 0, k)
    m.position.copy(from.clone().add(to).multiplyScalar(0.5))
    m.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), d.normalize())
    put(ball(r * 1.28, 24), joint, ...b, k)
  }
  put(round(1.9, 2.1, 1.15, 0.4), skin, 0, 3.5, 0, k)
  put(round(1.5, 0.8, 1, 0.3), joint, 0, 2.3, 0, k)
  put(rod(0.27, 0.5, 20), joint, 0, 4.75, 0, k)
  put(ball(0.78, 34), skin, 0, 5.55, 0.05, k).scale.set(0.9, 1.08, 0.98)
  for (const e of [-1, 1]) {
    put(ball(0.13, 16), matte('#14181e'), e * 0.27, 5.65, 0.74, k)
    put(ball(0.42, 24), joint, e * 1.12, 4.25, 0, k)
  }
  // The test marks: black and white quarters on the chest and either side of the head.
  const mark = (x, y, z, r, ry) => {
    const m = at(k, x, y, z, ry)
    put(new T.CircleGeometry(r, 32), matte('#ffffff'), 0, 0, 0, m)
    for (const a of [0, Math.PI]) put(new T.CircleGeometry(r * 0.9, 12, a, HALF), matte('#14181e'), 0, 0, 0.02, m)
  }
  mark(0, 3.7, 0.6, 0.55, 0)
  for (const e of [-1, 1]) mark(e * 0.71, 5.62, 0.1, 0.34, e * HALF)
  const p = POSES[pose]
  for (const [i, e] of [[0, 1], [2, -1]]) {
    limb([e * 1.15, 4.2, 0], p[i], 0.3)
    limb(p[i], p[i + 1], 0.27)
    limb([e * 0.5, 2.1, 0], p[i + 4], 0.36)
    limb(p[i + 4], p[i + 5], 0.32)
  }
})
const cone = thing((g) => {
  put(new T.ConeGeometry(0.95, 2.8, 18), matte('#ff7a2a'), 0, 1.5, 0, g)
  put(new T.CylinderGeometry(0.44, 0.62, 0.5, 18), matte('#ffffff'), 0, 1.45, 0, g)
  put(round(2.4, 0.24, 2.4, 0.1), dark(), 0, 0.12, 0, g)
})
const tyres = thing((g) => {
  for (let i = 0; i < 4; i++) put(new T.TorusGeometry(1.7, 0.75, 18, 44), dark(), (i % 2) * 0.24, 0.75 + i * 1.4, 0, g, HALF)
})

export const THINGS = {
  dome,
  drum,
  oculus,
  checksrotunda: checks(92, 123, 7.7, '#8f86a0'),
  checksengine: checks(230, 43, 7.2, '#5a3a38'),
  checkscrash: checks(64, 123, 8, '#8fa0ae'),
  medallion,
  spandrel,
  pump,
  wheelwindow,
  archwindow,
  column,
  flag,
  topiary,
  hedge,
  monogram,
  ropes,
  plinthrim,
  glowring,
  shadow1: shadowOf(14.6),
  shadow2: shadowOf(0),
  shadow3: shadowOf(-14.6),
  frame,
  bench,
  pendant,
  stagelamp,
  bend: bend(34, 1, 35),
  linebend1: linebend(29),
  linebend2: linebend(4),
  sconce,
  clock,
  till,
  bell,
  postcards,
  curtain,
  sculpture1,
  sculpture2,
  sculpture3,
  bigsix,
  piston,
  conrod,
  crank: throwOf,
  valve,
  gauge,
  gear1: gear(9.3, 20, copper()),
  gear2: gear(6.2, 14, steel()),
  dummystand: dummy('stand'),
  dummyreach: dummy('reach'),
  dummywave: dummy('wave'),
  dummycreep: dummy('creep'),
  cone,
  tyres,
}
