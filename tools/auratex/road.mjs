// What years of traffic leave on a town's road, drawn as see-through pictures (shared/RoadDetail
// lays them): the tone of the lanes, cracks, crazing, patches, tar seals, skids, paint worn through
// to the road, and the slush or leaves in the gutter.
//
// Those on the asphalt are drawn against it: a grey of LEVEL is the road's own colour, as the game tints
// the picture by the road's colour over LEVEL. So they stay right when the road is wet or snowed on.

export const LEVEL = 0.7

export function road({ sharp, tileFbm, fbmOf, noise2, smooth }) {
  let s = 1
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  // A picture `w` x `h` studs at `k` pixels a stud across: f(x, y, i, j) with x, y from its middle.
  const plate = (pw, ph, w, h, f) => {
    const buf = Buffer.alloc(pw * ph * 4)
    for (let j = 0; j < ph; j++) for (let i = 0; i < pw; i++) {
      const q = f(((i + 0.5) / pw - 0.5) * w, ((j + 0.5) / ph - 0.5) * h, i, j), o = (j * pw + i) * 4
      for (let c = 0; c < 4; c++) buf[o + c] = Math.round(Math.min(1, Math.max(0, q[c])) * 255)
    }
    return sharp(buf, { raw: { width: pw, height: ph, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  }
  // Stones in the asphalt: speckle with no grid in it, 0 to 1, a few pixels a stone. It repeats every 256 pixels.
  const speck = (off, blur = 1) => {
    const N = 256
    s = 9001 + off
    let g = Float32Array.from({ length: N * N }, rnd)
    for (let n = 0; n < blur; n++) {
      const q = new Float32Array(N * N)
      for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
        let v = 0
        for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) v += g[((j + b + N) % N) * N + ((i + a + N) % N)] * (a && b ? 1 : a || b ? 2 : 4)
        q[j * N + i] = v / 16
      }
      g = q
    }
    const wide = 1 / (blur === 1 ? 0.62 : 0.4)
    return (i, j) => Math.min(1, Math.max(0, (g[(j % N) * N + (i % N)] - 0.5) * wide + 0.5))
  }
  const gauss = (x, w) => Math.exp(-(x / w) * (x / w))

  // A broken line from a to b, bent again and again at ever smaller steps.
  const jag = (a, b, rough, n) => {
    let p = [a, b]
    for (let k = 0; k < n; k++) {
      const q = [p[0]]
      for (let i = 1; i < p.length; i++) {
        const [x0, y0] = p[i - 1], [x1, y1] = p[i], dx = x1 - x0, dy = y1 - y0, o = (rnd() - 0.5) * rough * (k > 2 ? 1.3 : 1), t = 0.4 + 0.2 * rnd()
        q.push([x0 + dx * t - dy * o, y0 + dy * t + dx * o], [x1, y1])
      }
      p = q
    }
    return p
  }
  // Cracks drawn into a field: for each pixel the crack's depth, and which side of it the pixel is on.
  const carve = (pw, ph, w, h, lines) => {
    const deep = new Float32Array(pw * ph), lip = new Float32Array(pw * ph)
    const width = fbmOf(noise2(3107))
    for (const { pts, wide, from = 1, to = 0 } of lines) {
      for (let i = 1; i < pts.length; i++) {
        const [x0, y0] = pts[i - 1], [x1, y1] = pts[i], t = i / pts.length
        const fade = Math.min(1, (from + (to - from) * t) * 1.25) * smooth(0, 0.06, t + from * 0.02)
        const half = (wide / 2) * (0.35 + 0.65 * fade) * (0.1 + 1.7 * smooth(0.25, 0.8, width(x0 * 1.9 + 40, y0 * 1.9 + 40, 4))), R = half + 0.13
        const i0 = Math.max(0, Math.floor(((Math.min(x0, x1) - R) / w + 0.5) * pw)), i1 = Math.min(pw - 1, Math.ceil(((Math.max(x0, x1) + R) / w + 0.5) * pw))
        const j0 = Math.max(0, Math.floor(((Math.min(y0, y1) - R) / h + 0.5) * ph)), j1 = Math.min(ph - 1, Math.ceil(((Math.max(y0, y1) + R) / h + 0.5) * ph))
        const dx = x1 - x0, dy = y1 - y0, L = dx * dx + dy * dy || 1e-6
        for (let j = j0; j <= j1; j++) for (let k = i0; k <= i1; k++) {
          const x = ((k + 0.5) / pw - 0.5) * w, y = ((j + 0.5) / ph - 0.5) * h
          const q = Math.min(1, Math.max(0, ((x - x0) * dx + (y - y0) * dy) / L)), ex = x - x0 - dx * q, ey = y - y0 - dy * q, d = Math.hypot(ex, ey), o = j * pw + k
          const a = (1 - smooth(half * 0.45, half + 0.018, d)) * (0.3 + 0.7 * fade)
          if (a > deep[o]) deep[o] = a
          // (Its far edge, broken and a shade lighter, and grit gathered along it.)
          const e = gauss(d - half - 0.03, 0.045) * fade * (ey > 0 ? 1 : 0.35)
          if (e > lip[o]) lip[o] = e
        }
      }
    }
    return { deep, lip }
  }
  const cracks = (pw, ph, w, h, off, lines) => {
    const { deep, lip } = carve(pw, ph, w, h, lines), grit = speck(off), gap = fbmOf(noise2(off + 9))
    return plate(pw, ph, w, h, (x, y, i, j) => {
      const d = deep[j * pw + i] * (0.62 + 0.45 * gap(x * 2.4 + 9, y * 2.4 + 9, 3) + 0.25 * (grit(i, j) - 0.5)), l = lip[j * pw + i] * (0.3 + 0.7 * grit(i, j)) * (1 - d)
      const a = Math.max(d * 0.86, l * 0.4)
      const g = d * 0.86 >= l * 0.4 ? 0.15 + 0.2 * grit(i, j) : LEVEL + 0.22
      return [g, g, g * 1.01, a]
    })
  }
  const branches = (pts, n, long, wide) => {
    const out = []
    for (let k = 0; k < n; k++) {
      const i = Math.floor(pts.length * (0.12 + 0.7 * ((k + rnd()) / n))), [x, y] = pts[i], [x2, y2] = pts[Math.min(pts.length - 1, i + 6)]
      const a = Math.atan2(y2 - y, x2 - x) + (rnd() < 0.5 ? -1 : 1) * (0.5 + 0.6 * rnd()), l = long * (0.4 + 0.8 * rnd())
      out.push({ pts: jag([x, y], [x + Math.cos(a) * l, y + Math.sin(a) * l], 0.6, 5), wide: wide * (0.5 + 0.3 * rnd()) })
    }
    return out
  }

  // ── The pictures ──
  // The lanes' tone: where wheels run it's polished darker, oil drips down each lane's middle, dirt
  // gathers to the kerb. Every one of these ends the same way on both halves of the road, so any of them
  // carries on into any other, either way round. By how much it's lighter (+) or darker than the road:
  const ends = tileFbm(3200, 3, 6, 4)
  const lanes = (y, b, w) => {
    const lane = Math.abs(y) - 2.9
    const wheel = gauss(Math.abs(lane) - 1.1, 0.5) * (0.5 + 0.9 * w), oil = gauss(lane + (w - 0.5) * 0.5, 0.33) * smooth(0.42, 0.7, b)
    const kerb = smooth(3.9, 5.7, Math.abs(y)) * (0.45 + b)
    return 0.1 * smooth(0.55, 0.25, b) - 0.13 * wheel - 0.16 * oil - 0.3 * kerb - 0.16 * smooth(0.5, 0.75, b)
  }
  const atEnd = (y) => lanes(y, ends(0.13, Math.abs(y) / 12), ends(0.6, Math.abs(y) / 12))
  // (Stones catching the light, more where the top's worn off.)
  const stones = speck(3260), pebbled = (i, j, w) => { const st = stones(i, j); return smooth(0.72, 1, st) * (0.1 + 0.14 * w) - smooth(0.3, 0, st) * 0.17 }
  const shade = (by) => { const g = by > 0 ? 0.95 : 0.29; return [g, g, g, Math.min(0.55, Math.abs(by))] }
  // (20 x 11.36)
  const tone = (off) => () => {
    const blot = tileFbm(off, 3, 3, 4), sway = tileFbm(off + 30, 4, 2, 3)
    return plate(1024, 512, 20, 11.36, (x, y, i, j) => {
      const u = x / 20 + 0.5, v = y / 11.36 + 0.5, w = sway(u, v), k = smooth(10, 6, Math.abs(x))
      return shade(atEnd(y) * (1 - k) + lanes(y, blot(u, v), w) * k + pebbled(i, j, w))
    })
  }
  // Where roads meet: each way's lanes run in and lose themselves, and the middle's rubbed all over. (20 x 20)
  const roadmeet = () => {
    const blot = fbmOf(noise2(3280)), w = fbmOf(noise2(3290))
    return plate(1024, 1024, 20, 20, (x, y, i, j) => {
      const kx = smooth(3, 10, Math.abs(x)) * smooth(6.6, 5.4, Math.abs(y)), ky = smooth(3, 10, Math.abs(y)) * smooth(6.6, 5.4, Math.abs(x)), b = blot(x * 0.35 + 9, y * 0.35 + 9, 4)
      // (Cars turning: dark arcs round each corner.)
      const r = Math.hypot(Math.abs(x) - 10, Math.abs(y) - 10), arc = (gauss(r - 6, 0.5) + gauss(r - 8.1, 0.5)) * 0.1 * (0.4 + w(x * 0.5 + 4, y * 0.5 + 4, 3))
      const mid = -0.06 - 0.18 * smooth(0.45, 0.75, b) + 0.1 * smooth(0.5, 0.25, b) - arc
      return shade(mid * (1 - kx) * (1 - ky) + atEnd(y) * kx + atEnd(x) * ky + pebbled(i, j, b))
    })
  }
  // Just repaved: black and even, rolled in two passes, the same out to its edges, so two fresh stretches join. (Any size)
  const roadfresh = () => {
    const b = fbmOf(noise2(3297)), fine = speck(3298)
    return plate(512, 512, 2, 2, (x, y, i, j) => {
      const g = 0.27 + 0.1 * (fine(i, j) - 0.5) + 0.05 * (b(x * 2.5 + 5, y * 2.5 + 5, 3) - 0.5) + 0.025 * gauss(y, 0.02)
      return [g, g * 1.01, g * 1.04, 0.84]
    })
  }
  // The dirt along a kerb by itself, for the sides of such a tile. The kerb's along its top. (12 x 2)
  const roadkerb = () => {
    const b = tileFbm(3295, 5, 1, 4)
    return plate(512, 96, 12, 2, (x, y, i, j) => {
      const u = x / 12 + 0.5, v = y / 2 + 0.5
      return [0.29, 0.29, 0.29, 0.34 * smooth(1, 0, v + 0.5 * (b(u, v) - 0.5)) * smooth(6, 5, Math.abs(x)) * smooth(1, 0.8, v) * (0.8 + 0.4 * stones(i, j))]
    })
  }
  // A long crack wandering down the lane with a few hairs off it. (10 x 5)
  const roadcrack = () => {
    s = 771
    const a = jag([-4.5, 0.9], [4.3, -0.7], 0.3, 8)
    return cracks(1024, 512, 10, 5, 3300, [{ pts: a, wide: 0.1, from: 1, to: 0.05 }, { pts: [...a].reverse().slice(-30), wide: 0.07, from: 1, to: 0 }, ...branches(a, 7, 1.3, 0.06)])
  }
  // One that runs from the kerb across the lane and forks. (5 x 5)
  const roadcracktwo = () => {
    s = 1913
    const a = jag([-0.4, 2.5], [0.5, -1.7], 0.42, 6), m = a[Math.floor(a.length * 0.45)]
    const b = jag(m, [1.9, -0.6], 0.45, 6)
    return cracks(512, 512, 5, 5, 3340, [{ pts: a, wide: 0.1, from: 1, to: 0 }, { pts: b, wide: 0.075, from: 0.9, to: 0 }, ...branches(a, 4, 0.9, 0.055), ...branches(b, 3, 0.7, 0.05)])
  }
  // Crazing: where the road's tired it breaks into little plates, worst in the middle. (5 x 5)
  const roadcraze = () => {
    s = 377
    const pts = []
    for (let i = -6; i <= 6; i++) for (let j = -6; j <= 6; j++) pts.push([(i + (rnd() - 0.5) * 0.95) * 0.5, (j + (rnd() - 0.5) * 0.95) * 0.5])
    const warp = fbmOf(noise2(3400)), grit = speck(3420), patch = fbmOf(noise2(3440))
    return plate(512, 512, 5, 5, (x, y, i, j) => {
      const wx = x + 0.28 * (warp(x * 2.2 + 9, y * 2.2, 4) - 0.5), wy = y + 0.28 * (warp(x * 2.2, y * 2.2 + 9, 4) - 0.5)
      let a = 9, b = 9
      for (const [px, py] of pts) { const d = Math.hypot(wx - px, wy - py); if (d < a) { b = a; a = d } else if (d < b) b = d }
      const near = smooth(2.5, 0.3, Math.hypot(x, y * 1.45) + 2.9 * (patch(x * 0.9 + 5, y * 0.9 + 5, 3) - 0.5)) * smooth(2.45, 1.9, Math.max(Math.abs(x), Math.abs(y)))
      const line = (1 - smooth(0.004 + 0.02 * near, 0.022 + 0.035 * near, b - a)) * smooth(0.06, 0.55, near - 0.35 * warp(x * 1.6 + 30, y * 1.6, 3) + 0.1)
      const dirt = near * 0.16
      const g = 0.14 + 0.2 * grit(i, j)
      return [g, g, g, Math.max(line * (0.6 + 0.3 * grit(i, j)), dirt * (0.5 + grit(i, j)))]
    })
  }
  // A square of newer, blacker asphalt let into the road: raked edges, a run of tar round it that's thick
  // here and gone there. (6 x 3.4)
  const roadpatch = () => {
    const wave = fbmOf(noise2(3500)), stone = speck(3520), tar = fbmOf(noise2(3540))
    return plate(768, 448, 6, 3.4, (x, y, i, j) => {
      const o = 0.14 * (wave(x * 2.2 + 9, y * 2.2 + 9, 5) - 0.5), ax = Math.abs(x) - 2.35, ay = Math.abs(y) - 1.15
      const d = (ax > 0 && ay > 0 ? Math.hypot(ax, ay) : Math.max(ax, ay)) - 0.12 + o // (inside < 0)
      const body = 1 - smooth(-0.03, 0.05, d), st = stone(i, j)
      const t = tar(x * 1.1 + 20, y * 1.1 + 20, 3), thick = 0.01 + 0.04 * smooth(0.4, 0.7, t)
      const seam = (1 - smooth(thick * 0.55, thick + 0.03, Math.abs(d - 0.02))) * (0.25 + 0.75 * smooth(0.34, 0.52, t)) * (0.8 + 0.3 * st)
      const spill = gauss(d, 0.22) * 0.14
      const g = seam > 0.45 ? 0.2 + 0.05 * st : 0.44 + 0.3 * (st - 0.5) + 0.1 * (wave(x * 0.8, y * 0.8, 3) - 0.5)
      return [g, g, g * 1.02, Math.max(body * 0.55, seam * 0.82, d > 0 ? spill : 0)]
    })
  }
  // A crack that's been filled: a poured bead of tar, fat and thin, soft-shouldered. (11 x 2.75)
  const roadseal = () => {
    s = 5501
    const line = jag([-5.1, 0.35], [5.1, -0.3], 0.2, 7), side = jag(line[44], [line[44][0] + 1.3, 1.1], 0.3, 5)
    const swell = fbmOf(noise2(3600)), grit = speck(3620)
    const near = (pts, x, y) => { let m = 9, at = 0; for (let i = 1; i < pts.length; i++) { const [a, b] = pts[i - 1], dx = pts[i][0] - a, dy = pts[i][1] - b, q = Math.min(1, Math.max(0, ((x - a) * dx + (y - b) * dy) / (dx * dx + dy * dy || 1e-6))), d = Math.hypot(x - a - dx * q, y - b - dy * q); if (d < m) { m = d; at = (i + q) / pts.length } } return [m, at] }
    return plate(1024, 256, 11, 2.75, (x, y, i, j) => {
      const [d1, t1] = near(line, x, y), [d2, t2] = near(side, x, y)
      const w = (t) => (0.035 + 0.1 * swell(x * 1.3 + 7, y * 0.6 + 7, 3)) * (smooth(0, 0.05, t) * (1 - smooth(0.94, 1, t)))
      const k = Math.max(1 - smooth(w(t1) * 0.6, w(t1) + 0.03, d1), (1 - smooth(w(t2) * 0.45, w(t2) * 0.75 + 0.05, d2)) * (1 - smooth(0.85, 1, t2)))
      const g = 0.22 + 0.1 * grit(i, j)
      return [g, g, g * 1.03, k * (0.74 + 0.14 * grit(i, j))]
    })
  }
  // Two tires pulled up short: they bite, then bite harder, and lift. (6 x 3)
  const roadskid = () => {
    const rough = fbmOf(noise2(3700)), stone = speck(3720)
    return plate(512, 256, 6, 3, (x, y, i, j) => {
      const lane = Math.abs(y - 0.05 * Math.sin(x)) - 0.95, t = x / 6 + 0.5
      const tread = (1 - smooth(0.16, 0.27, Math.abs(lane))) * (0.85 + 0.15 * Math.cos(lane * 62)) 
      const press = smooth(0.02, 0.55, t) * (1 - smooth(0.86, 0.95, t)) * (0.55 + 0.9 * (rough(x * 0.9 + 4, y * 5, 3) - 0.2))
      return [0.16, 0.16, 0.16, Math.min(0.62, 0.55 * tread * press) * (0.45 + 0.8 * stone(i, j))]
    })
  }
  // Paint worn through to the road: pinholes, chips that join up toward the edges and ends, and hair cracks.
  const worn = (pw, ph, w, h, off, bars, much) => {
    const big = fbmOf(noise2(off)), fine = fbmOf(noise2(off + 20)), bend = fbmOf(noise2(off + 30)), st = speck(off + 40), rub = fbmOf(noise2(off + 60))
    return plate(pw, ph, w, h, (x, y, i, j) => {
      let m = -9 // how far inside its bar
      for (const [cx, cy, bw, bh] of bars) m = Math.max(m, Math.min(bw / 2 - Math.abs(x - cx), bh / 2 - Math.abs(y - cy)))
      if (m < -0.06) return [LEVEL, LEVEL, LEVEL, 0]
      const edge = 1 - smooth(0, 0.3, m)
      const k = 0.55 * big(x * 1.1 + 30, y * 1.1 + 30, 4) + 0.45 * fine(x * 4 + 30 + 1.6 * bend(x * 5, y * 5 + 9, 3), y * 4 + 30 + 1.6 * bend(x * 5 + 9, y * 5, 3), 4) + 0.1 * edge + much * (rub(x * 0.35 + 5, y * 1.6 + 5, 2) - 0.5)
      const hole = smooth(0.57, 0.66, k + 0.16 * (st(i, j) - 0.5)), pin = smooth(0.62, 1, st(i, j)) * smooth(0.36, 0.6, k) * 0.6
      const film = 0.16 + 0.2 * smooth(0.4, 0.62, k) // (and it's greyed all over)
      const g = LEVEL * (0.9 + 0.2 * st(i, j))
      return [g, g, g, Math.max(hole * 0.92, pin, film)]
    })
  }
  const roaddash = () => worn(512, 96, 4.5, 0.8, 3800, [[0, 0, 4.5, 0.7]], 0.3)
  const roadzebra = () => worn(384, 1024, 3.5, 10.6, 3900, [-4.5, -1.5, 1.5, 4.5].map((y) => [0, y, 3.4, 1.6]), 0.4)

  // Slush shoved to the kerb: old snow, grey with grit, wet and glassy where it thins into the road. The kerb
  // is along the picture's top. Repeats along the road. (10 x 2.5)
  const roadslush = () => {
    const edge = tileFbm(4000, 5, 1, 4), lump = tileFbm(4040, 14, 4, 4), fine = tileFbm(4080, 44, 11, 3), dirt = tileFbm(4120, 7, 2, 4), grit = speck(4160)
    return plate(1024, 256, 10, 2.5, (x, y, i, j) => {
      const u = x / 10 + 0.5, v = y / 2.5 + 0.5
      const l = lump(u, v), f = fine(u, v), e = 0.34 + 0.95 * (edge(u, 0.5) - 0.5)
      const h = e - v * 0.92 + 0.34 * (l - 0.5) + 0.1 * (f - 0.5) + 0.12 // deep > 0
      const snow = smooth(0.0, 0.1, h), wet = smooth(-0.2, 0.08, h)
      // (Lit from above the picture: the lumps' slope.)
      const shade = 0.5 + 3.2 * (l - lump(u, v + 0.03)) + 1.6 * (f - fine(u, v + 0.012))
      const gr = smooth(0.42, 0.72, dirt(u, v)) * 0.75 + 0.35 * (1 - smooth(0.02, 0.3, h)), c = (0.74 + 0.26 * Math.min(1, Math.max(0, shade))) * (1 - 0.34 * gr) - 0.16 * smooth(0.7, 1, grit(i, j))
      const a = Math.max(snow * (0.72 + 0.26 * smooth(0.05, 0.25, h)), wet * 0.24) * (1 - smooth(0.9, 1, v))
      const k = snow, base = 0.2
      return [base + (c * 0.97 - base) * k, base + (c - base) * k, base + 0.02 + (c * 1.01 - base) * k, a]
    })
  }
  // Leaves blown to the kerb: along the top they lie deep, then here and there. (10 x 2.5)
  const roadleaves = async () => {
    s = 611
    const tones = ['#a8561f', '#c27a2a', '#8f3d1f', '#b8923a', '#7a4a24', '#9c6a2c']
    const leaf = 'M0 -10 C2 -7 6 -8 8 -6 C6 -3 8 1 6 3 C4 3 3 5 0 8 C-3 5 -4 3 -6 3 C-8 1 -6 -3 -8 -6 C-6 -8 -2 -7 0 -10 Z'
    const oval = 'M0 -11 C5 -6 5 3 0 9 C-5 3 -5 -6 0 -11 Z'
    let out = ''
    for (let i = 0; i < 230; i++) {
      const x = rnd() * 1024, y = 6 + 190 * Math.pow(rnd(), 2.1), r = rnd() * 360, k = 0.7 + 0.5 * rnd(), c = tones[Math.floor(rnd() * 6)], d = rnd() < 0.55 ? leaf : oval, sy = 0.55 + 0.45 * rnd()
      for (const o of x < 30 ? [0, 1024] : x > 994 ? [0, -1024] : [0]) out += `<g transform="translate(${x + o} ${y}) rotate(${r}) scale(${k} ${k * sy})"><path d="${d}" transform="translate(1.5 2.5)" fill="#14100c" opacity=".35"/><path d="${d}" fill="${c}"/><path d="M0 -8 L0 11" stroke="#4d2c14" stroke-width=".9" opacity=".7"/></g>`
    }
    return sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="256">${out}</svg>`)).png({ compressionLevel: 9 }).toBuffer()
  }
  return { roadtone: tone(3210), roadtonetwo: tone(3245), roadmeet, roadfresh, roadkerb, roadcrack, roadcracktwo, roadcraze, roadpatch, roadseal, roadskid, roaddash, roadzebra, roadslush, roadleaves }
}
