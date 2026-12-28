// The Velora Motor Museum's cars, drawn as Kegan approved them (its plan's pictures): the 16 exhibits, the
// Duchess and Pip. All of them made up. Each faces +x with its wheels on the ground.

import { T, ball, both, box, brass, chrome, clear, cut, dark, glow, group, headlamps, loft, matte, number, paint, pane, put, rod, round, strip, topSkin, tube, wheel } from './kit.mjs'

// The Duchess: a tall 1911 touring limousine, brass lamps and luggage on the roof.
export function duchess() {
  const col = '#1f5a4c'

  const g = group(null),
    P = paint(col),
    K = dark(),
    B = brass()
  loft(
    [
      [-9, 3.1, 2.6, 6.2, 0.05],
      [-8.6, 3.5, 2.5, 7, 0.05],
      [-4, 3.6, 2.4, 7, 0.04],
      [-0.6, 3.5, 2.4, 6.8, 0.04],
      [1.4, 2.7, 2.5, 6.3, 0.05],
      [4, 2.3, 2.6, 6.2, 0.08],
      [7.2, 2, 2.7, 6, 0.1],
      [7.4, 2, 2.7, 5.9, 0.1],
    ],
    P,
    g,
    { e: 5 },
  )
  loft(
    [
      [-8.6, 3.2, 6.8, 11.1, 0.04],
      [-8.3, 3.3, 6.8, 11.3, 0.04],
      [-1.2, 3.3, 6.8, 11.3, 0.04],
      [-0.9, 3.2, 6.8, 11.2, 0.04],
    ],
    P,
    g,
    { e: 7 },
  )
  loft(
    [
      [-9, 2.9, 11.1, 11.5, 0.1],
      [-8.5, 3.6, 11.1, 11.9, 0.12],
      [0, 3.6, 11.1, 11.9, 0.12],
      [0.7, 3.2, 11.1, 11.5, 0.1],
    ],
    K,
    g,
    { e: 5 },
  )
  // Its back window.
  put(round(0.2, 2.1, 3.7, 0.09), B, -8.62, 9.3, 0, g)
  put(round(0.3, 1.8, 3.4, 0.12), pane(), -8.64, 9.3, 0, g)
  for (const q of [-1, 1]) put(rod(0.1, 6.4, 10), B, -5, 12.5, q * 2.5, g, 0, 0, Math.PI / 2)
  for (let i = 0; i < 4; i++) put(rod(0.1, 5, 10), B, -8 + i * 2, 12.5, 0, g, Math.PI / 2)
  put(round(3.6, 1.5, 3.8, 0.3), matte('#7a4526'), -5.4, 13.3, 0, g)
  for (const x of [-6.5, -4.3]) put(round(0.35, 1.6, 3.95, 0.1), B, x, 13.3, 0, g)
  for (const q of [-1, 1]) {
    for (const x of [-6.6, -3]) {
      box(3, 2.9, 0.2, pane(), x, 9.2, q * 3.32, g)
      for (const y of [7.7, 10.7]) box(3.3, 0.16, 0.16, B, x, y, q * 3.42, g)
      for (const e of [-1.6, 1.6]) box(0.16, 3.1, 0.16, B, x + e, 9.2, q * 3.42, g)
      box(0.7, 0.14, 0.3, B, x + 1, 6.5, q * 3.62, g)
      box(0.07, 3.8, 0.06, K, x + 1.85, 4.9, q * 3.62, g)
    }
    for (let i = 0; i < 7; i++) box(0.12, 1.7, 0.08, K, 2.4 + i * 0.55, 4.8, q * (2.52 - i * 0.06), g)
    put(round(2.2, 2.4, 0.3, 0.1), matte('#8a2436'), -2.6, 8.6, q * 2.9, g)
    box(7.2, 0.12, 0.16, B, -4.6, 7.1, q * 3.5, g)
    for (const x of [-8, -2]) put(rod(0.1, 0.9, 8), B, x, 12.1, q * 2.4, g)
    put(rod(0.42, 0.5, 16), B, -9.05, 5.6, q * 2.4, g, 0, 0, Math.PI / 2)
    put(ball(0.36, 12), matte('#c4261c'), -9.3, 5.6, q * 2.4, g)
    for (const [x, s] of [
      [-6, 1],
      [5.6, 1],
    ]) {
      put(new T.TorusGeometry(2.75, 0.42, 10, 40, 2.6), K, x, 2.4, q * 3.4, g, 0, 0, 0.28).scale.z = 2.4
    }
    box(8.6, 0.3, 1.7, K, -0.3, 1.7, q * 3.6, g)
    wheel(g, -6, q * 3.4, 2.35, 0.9, { rolls: q > 0 ? 1 : 2, ri: 1.75, sp: 12, sw: 0.2, m: B, white: 1 })
    wheel(g, 5.6, q * 3.4, 2.35, 0.9, { rolls: q > 0 ? 3 : 4, ri: 1.75, sp: 12, sw: 0.2, m: B, white: 1 })
    put(new T.CylinderGeometry(0.35, 0.45, 1.1, 16), B, 0.3, 8.1, q * 3.6, g)
    put(new T.SphereGeometry(0.42, 10, 7), glow('#ffcf7a'), 0.3, 8.8, q * 3.6, g)
  }
  headlamps(g, 7.6, 5.5, 2.75, 1.05, col, B)
  box(0.35, 3.3, 3.5, B, 7.45, 4.4, 0, g)
  for (let i = -3; i < 4; i++) box(0.2, 2.7, 0.12, K, 7.62, 4.3, i * 0.42, g)
  put(new T.CylinderGeometry(0.35, 0.4, 0.6, 20), B, 7.3, 6.4, 0, g)
  put(new T.SphereGeometry(0.3, 10, 7), B, 7.3, 6.9, 0, g)
  put(new T.TorusGeometry(1.25, 0.13, 10, 24), K, 0.9, 8.4, -1.4, g, 0, Math.PI / 2 - 0.0, 0)
  {
    box(0.08, 2.6, 6, clear(), 1.4, 8.4, 0, g)
    for (const y of [7.1, 9.7]) box(0.16, 0.16, 6.2, B, 1.4, y, 0, g)
    for (const q of [-1, 1]) box(0.16, 2.7, 0.16, B, 1.4, 8.4, q * 3.05, g)
  }
  box(1.7, 0.7, 5.6, matte('#8a2436'), -0.2, 7.2, 0, g)
  return g
}

// Pip: a tiny 1930s racer, number 7.
export function pip() {
  const col = '#d8322b'

  const g = group(null),
    P = paint(col)
  loft(
    [
      [-9, 0.25, 3.1, 3.7, 0],
      [-7, 1.2, 2.4, 4.8, 0],
      [-3.4, 1.9, 1.8, 5.1, 0],
      [0, 2, 1.7, 4.8, 0],
      [4, 1.75, 1.8, 4.7, 0],
      [6.8, 1.35, 2.1, 4.4, 0],
      [7.4, 1.1, 2.3, 4.2, 0],
    ],
    P,
    g,
    { e: 2.4 },
  )
  loft(
    [
      [-7.2, 0.2, 4.6, 4.9, 0],
      [-4.8, 0.8, 4.4, 6.1, 0],
      [-3.7, 0.95, 4.4, 6.2, 0],
      [-3.4, 0.9, 4.4, 5.8, 0],
    ],
    P,
    g,
    { e: 2.3 },
  )
  put(new T.SphereGeometry(1.35, 30, 20), dark(), -2, 4.75, 0, g).scale.set(1.25, 0.35, 1)
  box(0.1, 0.9, 2.2, pane(), -0.3, 5.3, 0, g).rotation.z = 0.5
  for (const q of [-1, 1]) {
    for (const x of [-4.8, 5]) {
      wheel(g, x, q * 3.9, 2.05, 1, { rolls: (x < 0 ? 1 : 3) + (q > 0 ? 0 : 1), ri: 1.35, sp: 18, wire: 1, white: 0 })
      box(0.35, 0.35, 3, chrome(), x, 2.05, q * 2.4, g)
    }
    put(rod(0.28, 8.5, 16), chrome(), -2.6, 2.6, q * 2.25, g, 0, 0, Math.PI / 2)
    for (let i = 0; i < 4; i++) put(rod(0.16, 1.2, 10), chrome(), 1.2 + i * 0.9, 3.0, q * 2.05, g, 0.9 * q)
    const c = put(rod(1.25, 0.12, 24), matte('#f4efe2'), -3.6, 3.75, q * 1.98, g, Math.PI / 2)
    number(g, '7', -3.6, 3.75, q * 2.06, q > 0 ? 0 : Math.PI, 1.9)
  }
  headlamps(g, 6.6, 4.6, 1.25, 0.85, col)
  put(new T.TorusGeometry(1.05, 0.16, 12, 24), chrome(), 7.45, 3.2, 0, g, 0, Math.PI / 2)
  for (let i = -3; i < 4; i++) box(0.1, 1.7, 0.08, chrome(), 7.42, 3.2, i * 0.26, g)
  return g
}

// A pair of seats (two pairs with two), at x, y.
const seats = (g, c, x, y, w = 2.2, two = 0) => {
  for (let r = 0; r <= two; r++)
    for (const q of [-1, 1]) {
      put(round(2, 0.8, w, 0.3), matte(c), x - r * 3.6, y, q * 1.45, g)
      put(round(0.8, 2.2, w, 0.3), matte(c), x - 1 - r * 3.6, y + 1.1, q * 1.45, g, 0, 0, 0.16)
    }
}
// The steering wheel and its column.
const wheelS = (g, x, y, z) => {
  put(new T.TorusGeometry(0.95, 0.11, 10, 36), dark(), x, y, z, g, 0, Math.PI / 2 + 0.0, 0).rotation.set(0, Math.PI / 2, 0)
  box(0.12, 0.14, 1.8, chrome(), x, y, z, g)
  put(rod(0.1, 1.6, 8), dark(), x + 0.7, y - 0.4, z, g, 0, 0, 1.1)
}
// An open car's windscreen, h tall and w wide.
const shield = (g, x, y, h, w, m, rz = 0.35) => {
  const k = new T.Group()
  k.position.set(x, y, 0)
  k.rotation.z = rz
  g.add(k)
  box(0.08, h, w, clear(), 0, h / 2, 0, k)
  for (const e of [0, h]) box(0.16, 0.16, w + 0.2, m, 0, e, 0, k)
  for (const q of [-1, 1]) box(0.16, h, 0.16, m, 0, h / 2, (q * w) / 2, k)
}
// The cars from before the war: long bonnets, separate wings, upright grilles.
function prewar(o) {
  const g = group(null),
    P = paint(o.c),
    F = paint(o.f || o.c),
    C = o.br ? brass() : chrome(),
    K = dark(),
    R0 = o.R || 2.2,
    b = o.boat
  const BODY = [
    [-9.6, b ? 0.15 : 2.4, 3.3, b ? 4.4 : 5, 0.1],
    [-8.2, b ? 1.7 : 3.2, 2.6, b ? 5.4 : 6, 0.1],
    [-4, 3.5, 2.3, 6.2, 0.06],
    [0, 3.4, 2.3, 6.2, 0.06],
    [2, 2.7, 2.4, 6.05, 0.08],
    [5, 2.25, 2.5, 5.85, 0.12],
    [8.3, 1.75, 2.6, 5.5, 0.12],
    [8.5, 1.7, 2.6, 5.45, 0.12],
  ]
  loft(BODY, P, g, { e: 4 })
  strip(BODY, 4, [b ? -7.6 : -8.9, 8.2], [b ? 4.9 : 5.3, 4.95], 0.07, C, g)
  for (const x of [0.9, -2.7]) cut(BODY, 4, x, [2.7, 5.85], K, g)
  for (const q of [-1, 1]) {
    if (o.cycle) {
      for (const x of [-6, 6]) put(new T.TorusGeometry(R0 + 0.35, 0.36, 10, 40, 2.7), F, x, R0, q * 3.7, g, 0, 0, 0.22).scale.z = 2.6
    } else {
      loft(
        [
          [2, 0.7, 2, 2.5, 0],
          [3.6, 1, 2.3, 4.3, 0],
          [6, 1.15, 2.4, 5.1, 0],
          [8.2, 1, 2.2, 4.4, 0],
          [9.3, 0.3, 2.4, 3, 0],
        ],
        F,
        g,
        { e: 2.5 },
      ).position.z = q * 3.75
      loft(
        [
          [-9.6, 0.3, 2.4, 3, 0],
          [-8.4, 1, 2.2, 4.4, 0],
          [-6, 1.15, 2.4, 5.1, 0],
          [-3.6, 1, 2, 4, 0],
          [-2.4, 0.7, 1.9, 2.4, 0],
        ],
        F,
        g,
        { e: 2.5 },
      ).position.z = q * 3.75
    }
    put(round(6.4, 0.3, 1.7, 0.12), K, 0, 1.9, q * 3.75, g)
    for (let i = 0; i < 3; i++) box(6, 0.1, 0.12, C, 0, 2.08, q * (3.3 + i * 0.4), g)
    for (const x of [-6, 6]) {
      put(rod(R0 * 1.02, 1, 24), dark(), x, R0, q * 3.35, g, Math.PI / 2)
      wheel(g, x, q * 3.95, R0, 1.15, { ri: R0 * 0.7, sp: o.sp || 14, sw: 0.2, wire: o.wire, white: o.w, m: o.wm ? paint(o.wm) : C, cap: C })
    }
    for (let i = 0; i < 8; i++) box(0.13, 1.5, 0.08, K, 3 + i * 0.55, 4.4, q * (2.55 - i * 0.07), g)
    box(0.8, 0.16, 0.3, C, -2, 5.2, q * 3.55, g)
  }
  loft(
    [
      [-0.2, 1.75, 2.3, 5.6, 0.1],
      [0.35, 1.8, 2.3, 5.75, 0.12],
    ],
    C,
    g,
    { e: 4, n: 8 },
  ).position.x = 8.6
  for (let i = -4; i < 5; i++) box(0.12, 2.5, 0.1, K, 9, 3.9, i * 0.32, g)
  put(new T.ConeGeometry(0.25, 1.1, 14), C, 8.4, 6.1, 0, g, 0, 0, -1.1)
  headlamps(g, 8.1, 5.3, 2.35, 0.82, o.c)
  put(rod(0.13, 5, 10), C, 7.7, 4.7, 0, g, Math.PI / 2)
  for (const q of [-1, 1]) put(new T.CylinderGeometry(0.16, 0.2, 2.2, 10), C, 7.7, 4, q * 2.35, g)
  // Bumpers on their irons, and a tail lamp on each back wing.
  for (const e of [10.1, -10.2]) {
    put(new T.CapsuleGeometry(0.24, 7, 6, 16), C, e, 2.6, 0, g, Math.PI / 2)
    for (const q of [-1, 1]) put(round(2.6, 0.26, 0.4, 0.1), K, e - Math.sign(e) * 1.3, 2.62, q * 1.2, g)
  }
  for (const q of [-1, 1]) {
    const [x, y] = o.cycle ? [-6 - (R0 + 0.6) * 0.8, R0 + (R0 + 0.6) * 0.6] : [-9.2, 3.5]
    put(rod(0.36, 0.5, 14), C, x + 0.12, y, q * 3.75, g, 0, 0, Math.PI / 2)
    put(ball(0.31, 12), matte('#c4261c'), x - 0.1, y, q * 3.75, g)
  }
  if (!b && !o.bed) {
    const s = wheel(g, -10.1, 0.001, 1.7, 0.8, { ri: 1.1, sp: 10, wire: 1, white: o.w, m: C })
    s.position.set(-10, 4.4, 0)
    s.rotation.y = -Math.PI / 2
  }
  if (o.bed) {
    loft(
      [
        [-3.4, 3, 5.8, 9.2, 0.08],
        [-3, 3.3, 5.8, 10, 0.1],
        [-0.6, 3.3, 5.8, 10.1, 0.1],
        [0.4, 3.1, 5.8, 9.8, 0.1],
        [1.3, 3, 5.8, 6.3, 0.06],
      ],
      P,
      g,
      { e: 4.4 },
    )
    for (const q of [-1, 1]) {
      put(round(2.9, 2.5, 0.2, 0.12), C, -1.4, 8, q * 3.08, g, q * -0.07)
      put(round(2.6, 2.2, 0.3, 0.12), pane(), -1.4, 8, q * 3.1, g, q * -0.07)
      box(5.8, 2.4, 0.4, F, -6.5, 6.6, q * 3.1, g)
      box(5.9, 0.3, 0.6, C, -6.5, 7.8, q * 3.1, g)
      for (let i = 0; i < 3; i++) box(0.3, 2.2, 0.5, matte('#8a5a34'), -8.4 + i * 1.9, 6.6, q * 3.2, g)
    }
    put(round(0.2, 2.4, 5, 0.09), pane(), 0.95, 8, 0, g, 0, 0, 0.24)
    box(0.4, 2.4, 6.4, F, -9.4, 6.6, 0, g)
    box(6, 0.3, 6, matte('#8a5a34'), -6.4, 5.9, 0, g)
    for (const [x, z, c] of [
      [-7.6, -1.2, '#c98a4a'],
      [-5.4, 1, '#b0703a'],
    ]) {
      put(round(2, 1.9, 2.2, 0.12), matte(c), x, 7, z, g)
      for (const e of [-0.6, 0.6]) box(2.06, 0.24, 2.26, matte('#7a4a26'), x, 7 + e, z, g)
    }
  } else if (o.roof) {
    const fr = o.fast
      ? [
          [-9.2, 1.6, 5.4, 5.9, 0.1],
          [-7.4, 2.8, 5.6, 8.4, 0.14],
          [-4.4, 3.2, 5.7, 9.7, 0.16],
          [-0.8, 3.2, 5.7, 9.8, 0.16],
          [0.5, 3.1, 5.8, 9.2, 0.14],
          [1.7, 2.9, 5.8, 6.3, 0.1],
        ]
      : [
          [-8.4, 3, 5.8, 9.4, 0.06],
          [-8, 3.2, 5.8, 10, 0.08],
          [-0.8, 3.2, 5.8, 10.1, 0.08],
          [0.3, 3.1, 5.8, 9.8, 0.08],
          [1.1, 3, 5.8, 6.3, 0.06],
        ]
    loft(fr, F, g, { e: 5 })
    for (const q of [-1, 1])
      for (const [x, w] of o.fast
        ? [
            [-4.45, 1.9],
            [-1.6, 2.8],
          ]
        : [
            [-6.3, 2.4],
            [-2.4, 3],
          ]) {
        // (The fast roof's back windows sit lower and lean in more, under its falling line.)
        const low = o.fast && x < -4 ? 0.45 : 0, lean = q * (low ? -0.1 : -0.06)
        put(round(w + 0.3, 2.5 - low, 0.2, 0.09), C, x, 7.95 - low / 2, q * (o.fast ? 2.92 : 3.02), g, lean)
        put(round(w, 2.2 - low, 0.3, 0.12), pane(), x, 7.95 - low / 2, q * (o.fast ? 2.94 : 3.04), g, lean)
      }
    const ws = put(round(0.2, 2.5, 4.9, 0.09), pane(), o.fast ? 1.02 : 0.78, 8, 0, g, 0, 0, o.fast ? 0.32 : 0.2)
    box(0.24, 2.5, 0.14, C, o.fast ? 1.05 : 0.82, 8, 0, g).rotation.z = o.fast ? 0.32 : 0.2
  } else {
    // The cockpit's dark floor: the whole of the back behind the doors, but only as far as the seats when
    // the tail narrows to a point.
    if (b) put(round(4.6, 0.5, 5.2, 0.2), K, -2, 6.02, 0, g)
    else put(round(6.4, 0.5, 5.4, 0.2), K, -3.4, 6.05, 0, g)
    seats(g, o.s || '#8a2436', -2, 6.2, 2.2, o.two ? 1 : 0)
    wheelS(g, -0.2, 7.3, -1.4)
    shield(g, 1.2, 6.1, 2.1, 5.6, C, 0.2)
    if (!b)
      loft(
        [
          [-8.8, 2.6, 6, 6.6, 0.1],
          [-8, 3.1, 6, 7.5, 0.1],
          [-6.6, 3.1, 6, 7.1, 0.1],
        ],
        matte(o.t || '#d8c7a4'),
        g,
        { e: 3, n: 16 },
      )
  }
  return g
}
// The wide cars of the fifties and later: one smooth body, wheels tucked in, fins or a fast back.
function post(o) {
  const g = group(null),
    P = paint(o.c),
    C = chrome(),
    K = dark(),
    L = o.L || 11,
    W0 = o.W || 4.2,
    H0 = o.H || 4.8,
    T2 = paint(o.c2 || '#fbf4e4')
  const BODY = [
    [-L, W0 - 0.5, 1.9, H0 - 0.6, 0.05],
    [-L + 0.6, W0, 1.6, H0, 0.06],
    [-L / 2, W0 + 0.15, 1.4, H0 + (o.hip || 0), 0.06],
    [0, W0 + 0.1, 1.4, H0 - 0.1, 0.06],
    [L * 0.55, W0 + 0.1, 1.5, H0 - 0.1 + (o.hip || 0) * 0.5, 0.08],
    [L - 1, W0 - 0.1, 1.6, H0 - 0.4, 0.08],
    [L - 0.3, W0 - 0.5, 1.8, H0 - 0.9, 0.08],
  ]
  loft(BODY, P, g, { e: 4.2 })
  strip(BODY, 4.2, [-L + 0.3, L - 0.8], o.c2 ? [2.45, 2.45] : [2.9, 2.9], 0.09, C, g)
  for (const x of [L * 0.18, -L * 0.2]) cut(BODY, 4.2, x, [1.9, H0 - 0.35], K, g)
  const xw = L * 0.61,
    R0 = o.R || 1.95
  for (const q of [-1, 1]) {
    for (const x of [-xw, xw]) {
      put(rod(R0 * 1.08, 1.2, 36), dark(), x, R0 + 0.04, q * (W0 - 0.42), g, Math.PI / 2)
      wheel(g, x, q * (W0 - 0.22), R0, 1.1, { white: o.w, disc: o.w, sp: o.sp || 5, sw: 0.55, ri: R0 * (o.w ? 0.58 : 0.68) })
    }
    if (o.fin) {
      loft(
        [
          [-L - 0.9, 0.1, H0 - 0.3, H0, 0],
          [-L - 0.2, 0.3, H0 - 1, H0 + o.fin, 0.5],
          [-L * 0.6, 0.32, H0 - 0.7, H0 + o.fin * 0.45, 0.4],
          [-L * 0.25, 0.12, H0 - 0.5, H0 - 0.1, 0],
        ],
        P,
        g,
        { e: 2.4 },
      ).position.z = q * (W0 - 0.3)
      for (const e of [0, 0.75]) put(new T.SphereGeometry(0.32, 10, 7), matte('#c4261c'), -L - 0.45, H0 - 0.2 - e, q * (W0 - 0.3), g)
    } else put(round(0.2, 0.6, 1.8, 0.08), matte('#c4261c'), -L - 0.05, H0 - 1.2, q * (W0 - 1.4), g)
    if (o.c2)
      loft(
        [
          [-L * 0.95, 0.1, 2.5, 3.9, 0],
          [-L * 0.4, 0.14, 2.6, 3.8, 0],
          [L * 0.2, 0.05, 3.1, 3.4, 0],
        ],
        T2,
        g,
        { e: 3 },
      ).position.z = q * (W0 + 0.02)
    box(0.8, 0.16, 0.3, C, -L * 0.12, 3.9, q * (W0 + 0.14), g)
    // The door mirror: a bent arm up out of the wing, a rounded shell, its glass to the driver.
    const mx = L * 0.2
    put(tube([[mx + 0.15, H0 - 0.62, q * (W0 - 0.6)], [mx + 0.05, H0 - 0.05, q * (W0 - 0.35)], [mx, H0 + 0.4, q * (W0 - 0.02)]], 0.08, 8, 7), C, 0, 0, 0, g)
    put(round(0.34, 0.56, 0.86, 0.16), C, mx, H0 + 0.58, q * (W0 + 0.05), g)
    put(round(0.06, 0.4, 0.68, 0.03), dark(), mx - 0.17, H0 + 0.58, q * (W0 + 0.05), g)
  }
  for (const e of [1, -1])
    loft(
      [
        [-0.35, W0, 1.5, 2.35, 0],
        [0.35, W0 - 0.2, 1.5, 2.35, 0],
      ],
      C,
      g,
      { e: 4, n: 8 },
    ).position.x = e * (L - 0.1)
  for (let i = -6; i < 7; i++) box(0.2, 0.9, 0.12, C, L - 0.25, 3, i * 0.32, g)
  headlamps(g, L - 0.4, H0 - 1.35, W0 - 1.05, 0.72, o.c)
  if (o.stripe)
    for (const q of [-1, 1])
      loft(
        [
          [2, 0.4, H0 - 0.3, H0 + 0.03 + (o.hip || 0) * 0.16, 0],
          [L * 0.55, 0.4, H0 - 0.3, H0 + 0.02 + (o.hip || 0) * 0.5, 0],
          [L - 1.2, 0.4, H0 - 0.9, H0 - 0.26, 0],
        ],
        T2,
        g,
        { e: 4, n: 16 },
      ).position.z = q * 0.75
  if (o.scoop) put(round(2.6, 0.7, 2, 0.25), K, L * 0.5, H0 + 0.15, 0, g)
  const B = o.cab || [-6.4, -4.8, -1.4, 1.2, 3.4],
    h = o.h || 2.7
  if (o.roof) {
    loft(
      [
        [B[0], 2.4, H0 - 0.4, H0 - 0.1, 0.2],
        [B[1], 3.3, H0 - 0.4, H0 + h * 0.8, 0.2],
        [B[2], 3.4, H0 - 0.4, H0 + h, 0.2],
        [B[3], 3.3, H0 - 0.4, H0 + h * 0.8, 0.2],
        [B[4], 2.9, H0 - 0.5, H0 - 0.2, 0.2],
      ],
      pane(),
      g,
      { e: 3.4 },
    )
    loft(
      [
        [B[0] + (o.fast ? 0.2 : 1.1), 2.3, H0 + (o.fast ? 0 : h * 0.62), H0 + (o.fast ? 0.25 : h * 0.8), 0.1],
        [B[1] + 0.3, 2.85, H0 + h * 0.72, H0 + h * 0.95, 0.1],
        [B[2], 2.95, H0 + h * 0.86, H0 + h + 0.16, 0.1],
        [B[3] - 0.4, 2.75, H0 + h * 0.72, H0 + h * 0.95, 0.1],
      ],
      o.c2 ? T2 : P,
      g,
      { e: 4 },
    )
    for (const q of [-1, 1]) box(0.4, h * 0.8, 0.2, o.c2 ? T2 : P, (B[1] + B[2]) / 2, H0 + h * 0.42, q * 3.13, g).rotation.x = q * -0.17
  } else {
    put(round(6.8, 0.5, W0 * 2 - 1.4, 0.2), K, -1.8, H0 - 0.1, 0, g)
    seats(g, o.s || '#f4ead6', -0.6, H0 + 0.05, 2.3, o.two ? 1 : 0)
    wheelS(g, 1.2, H0 + 1, -1.5)
    shield(g, 2.6, H0 - 0.1, 1.9, 6, C, 0.5)
    if (o.two)
      loft(
        [
          [-6.8, 2.9, H0 - 0.1, H0 + 0.4, 0.1],
          [-6.1, 3.3, H0 - 0.1, H0 + 0.95, 0.1],
          [-5.2, 3.3, H0 - 0.1, H0 + 0.5, 0.1],
        ],
        matte('#f4ead6'),
        g,
        { e: 3, n: 14 },
      )
  }
  return g
}
// Pickle, a round little city car.
const mini = () => {
  const g = group(null),
    P = paint('#8fbf5a'),
    C = chrome(),
    K = dark()
  const BODY = [
    [-6.6, 1.6, 2.2, 4, 0.1],
    [-5.8, 3.2, 1.5, 5.4, 0.1],
    [-2, 3.7, 1.3, 5.8, 0.08],
    [2.6, 3.6, 1.3, 5.5, 0.08],
    [5.6, 3.1, 1.5, 4.7, 0.1],
    [6.5, 1.8, 2, 3.8, 0.1],
  ]
  loft(BODY, P, g, { e: 2.9 })
  strip(BODY, 2.9, [-6, 6], [3.2, 3], 0.08, C, g)
  for (const x of [1.6, -2.6]) cut(BODY, 2.9, x, [1.9, 5.2], K, g)
  const CABIN = [
    [-5, 1.8, 5, 5.5, 0.2],
    [-3.2, 2.9, 5, 8.3, 0.2],
    [0, 3.1, 5, 8.7, 0.2],
    [2.4, 2.8, 5, 7.4, 0.2],
    [4.2, 2.2, 4.6, 5, 0.2],
  ]
  loft(CABIN, pane(), g, { e: 2.7 })
  topSkin(CABIN, 2.7, 7.6, 0.07, matte('#f4efe2'), g)
  for (const q of [-1, 1]) {
    for (const x of [-4, 4]) {
      put(rod(1.72, 1, 24), K, x, 1.56, q * 2.95, g, Math.PI / 2)
      wheel(g, x, q * 3.3, 1.5, 0.95, { white: 1, disc: 1, ri: 0.85 })
    }
    box(0.7, 0.16, 0.3, C, -1.6, 4.4, q * 3.62, g)
    put(rod(0.42, 0.3, 16), C, -6.42, 3.5, q * 1.75, g, 0, 0, Math.PI / 2)
    put(ball(0.36, 12), matte('#c4261c'), -6.52, 3.5, q * 1.75, g)
  }
  headlamps(g, 5.5, 4.5, 2, 0.8, '#8fbf5a')
  for (const e of [6.9, -7]) {
    put(new T.CapsuleGeometry(0.22, 4.6, 6, 14), C, e, 2.1, 0, g, Math.PI / 2)
    for (const q of [-1, 1]) put(round(1.2, 0.24, 0.36, 0.1), K, e - Math.sign(e) * 0.6, 2.12, q * 1.1, g)
  }
  // The roof rack, on its four feet.
  for (const q of [-1, 1]) {
    put(rod(0.09, 3.6, 8), C, -1, 9.15, q * 1.5, g, 0, 0, Math.PI / 2)
    for (const x of [-2.4, 0.4]) put(rod(0.09, 1.1, 8), C, x, 8.62, q * 1.5, g)
  }
  for (const x of [-2.4, -1, 0.4]) put(rod(0.09, 3.2, 8), C, x, 9.15, 0, g, Math.PI / 2)
  return g
}
// Hopscotch, a rally car.
const hatch = () => {
  const g = post({ c: '#d8452f', roof: 1, L: 8.4, W: 3.6, H: 4.9, R: 1.8, cab: [-7.6, -6.6, -1.4, 1, 3.2], h: 3.2, sp: 8 })
  // Two rally lamps low over the bumper, clear of its eyes.
  for (const q of [-1, 1]) {
    put(rod(0.6, 0.6, 24), chrome(), 8.4, 2.85, q * 0.8, g, 0, 0, Math.PI / 2)
    put(rod(0.5, 0.08, 24), matte('#f6efd8'), 8.72, 2.85, q * 0.8, g, 0, 0, Math.PI / 2)
  }
  for (const q of [-1, 1]) {
    put(rod(1, 0.08, 24), matte('#f4efe2'), 0, 3.5, q * 3.8, g, Math.PI / 2)
    number(g, '12', 0, 3.5, q * 3.86, q > 0 ? 0 : Math.PI, 1.4)
  }
  loft(
    [
      [2.6, 2.2, 4.7, 5, 0],
      [4.6, 2.1, 4.7, 4.96, 0],
      [6.8, 1.8, 4.4, 4.74, 0],
    ],
    matte('#f4efe2'),
    g,
    { e: 5, n: 12 },
  )
  return g
}
// Sandpiper, a beach buggy.
const buggy = () => {
  const g = group(null),
    P = paint('#f0803a'),
    C = chrome(),
    K = dark()
  loft(
    [
      [-7.4, 1.6, 3.2, 4.6, 0.1],
      [-6, 2.6, 2.4, 5.2, 0.1],
      [-2, 2.7, 1.9, 4.6, 0.1],
      [2, 2.6, 1.9, 4.7, 0.1],
      [5.6, 2.2, 2.3, 4.7, 0.15],
      [7.8, 1.3, 2.7, 3.8, 0.1],
    ],
    P,
    g,
    { e: 3 },
  )
  for (const q of [-1, 1]) {
    loft(
      [
        [-9, 0.6, 3.6, 4.2, 0],
        [-7.4, 1.3, 4.3, 5.2, 0],
        [-5, 1.3, 4.2, 5.2, 0],
        [-3.4, 0.5, 3, 3.6, 0],
      ],
      P,
      g,
      { e: 2.6 },
    ).position.z = q * 3.4
    loft(
      [
        [3.2, 0.5, 2.6, 3.2, 0],
        [4.8, 1.1, 3.8, 4.6, 0],
        [6.8, 1.1, 3.7, 4.5, 0],
        [8, 0.5, 3, 3.5, 0],
      ],
      P,
      g,
      { e: 2.6 },
    ).position.z = q * 3.2
    wheel(g, -6, q * 3.7, 2.2, 1.9, { ri: 1.25, sp: 8, sw: 0.4 })
    wheel(g, 5.8, q * 3.4, 1.85, 1.4, { ri: 1.1, sp: 8, sw: 0.4 })
    put(new T.CylinderGeometry(0.26, 0.3, 3.4, 14), C, -8.2, 4.6, q * 1.1, g, 0, 0, 0.7)
  }
  const tb = (p) => put(new T.TubeGeometry(new T.CatmullRomCurve3(p.map((a) => new T.Vector3(...a))), 40, 0.2, 12), C, 0, 0, 0, g)
  tb([
    [-4, 4.4, -2.4],
    [-4, 7.6, -2.3],
    [-4, 8.4, -1],
    [-4, 8.4, 1],
    [-4, 7.6, 2.3],
    [-4, 4.4, 2.4],
  ])
  for (const q of [-1, 1])
    tb([
      [-4, 8, q * 2],
      [-6, 6.6, q * 1.8],
      [-7, 5, q * 1.6],
    ])
  seats(g, '#2a2f38', -1.4, 4.7, 1.9)
  wheelS(g, 0.9, 5.7, -1.3)
  shield(g, 2.2, 4.6, 2.1, 4.4, C, 0.35)
  put(round(2.4, 1.6, 2.6, 0.3), K, -7.4, 5.4, 0, g)
  for (let i = 0; i < 4; i++) put(rod(0.22, 0.9, 12), C, -8 + i * 0.5, 6.5, 0, g)
  headlamps(g, 6.6, 5, 1.7, 0.75, '#f0803a')
  return g
}
// Which exhibits wear white-wall tyres (shared/MotorMuseum EXHIBITS says so too; tests/motormuseum checks).
const WHITE = new Set([1, 3, 5, 7, 9, 11, 13, 15])
// Exhibit n, as numbered on the museum's plinths.
export const exhibit = (n) => {
  const w = WHITE.has(n)
  switch (n) {
    case 1:
      return prewar({ c: '#1f3f6b', f: '#17191e', roof: 1, w, br: 1, cycle: 1, R: 2.35 })
    case 2:
      return prewar({ c: '#2e3440', roof: 1, fast: 1, w })
    case 3:
      return prewar({ c: '#e0b060', f: '#5a3420', roof: 1, w, cycle: 1, R: 2.1, wm: '#e0b060', sp: 12 })
    case 4:
      return prewar({ c: '#e2812d', f: '#e2812d', bed: 1, w, sp: 6 })
    case 5:
      return prewar({ c: '#7a1f34', f: '#7a1f34', w, wire: 1, sp: 22, two: 1, s: '#d8b98a' })
    case 6: {
      const g = prewar({ c: '#2f74c0', w, boat: 1, wire: 1, sp: 22, s: '#e8dcc4' })
      for (const q of [-1, 1]) {
        put(rod(1.1, 0.3, 28), matte('#f4efe2'), -0.95, 4, q * 3.42, g, Math.PI / 2)
        number(g, '21', -0.95, 4, q * 3.59, q > 0 ? 0 : Math.PI, 1.45)
      }
      return g
    }
    case 7:
      return prewar({ c: '#f0cf4a', f: '#17191e', w, cycle: 1, br: 1, R: 2.35, s: '#3a2416', t: '#3a2a20', wm: '#f0cf4a', sp: 12 })
    case 8:
      return prewar({ c: '#e8e2d2', f: '#2f6b5a', w, boat: 1, cycle: 1, s: '#2f6b5a', wire: 1, sp: 20 })
    case 9:
      return post({ c: '#58b8c9', c2: '#fbf4e4', roof: 1, fin: 1.5, w })
    case 10:
      return post({ c: '#5a3a8a', roof: 1, fast: 1, L: 11.2, H: 4.7, hip: 0.5, h: 2.4, cab: [-9.6, -5, -1.6, 0.8, 3.2], w, scoop: 1, stripe: 1, R: 2.05 })
    case 11:
      return mini()
    case 12:
      return hatch()
    case 13:
      return post({ c: '#ea7f9c', c2: '#fbf4e4', fin: 2.3, L: 11.8, two: 1, w })
    case 14:
      return post({ c: '#1f5fae', L: 9.6, H: 4.4, hip: 0.6, w, stripe: 1, sp: 10, R: 2.05, s: '#2a2f38' })
    case 15:
      return post({ c: '#f2e6a0', L: 8.6, W: 3.7, H: 4.4, hip: 0.35, w, s: '#a03a34', R: 1.8 })
    case 16:
      return buggy()
  }
}
