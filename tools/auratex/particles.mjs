// The auras' own particle, ring, beam and crown pictures (client/Auras), drawn large (512 or 1024
// pixels) so they stay sharp close up. Everything is white or grey so the game tints it, the shading
// is in the grey, and every picture has faded to nothing before its edge, so no square ever shows.
// Beams' pictures run down the beam (top at Attachment0) with the soft sides to left and right.

const TAU = Math.PI * 2
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
const gauss = (x, w) => Math.exp(-(x / w) * (x / w))
const mix = (a, b, t) => a + (b - a) * t
const clamp = (v) => Math.min(1, Math.max(0, v))
const random = (s) => { const r = () => (s = (s * 16807) % 2147483647) / 2147483647; for (let i = 0; i < 9; i++) r(); return r }
const f2 = (v) => v.toFixed(2)

// Noise that repeats every `px` across and `py` down, and layers of it (0..1).
function tiled(seed, px, py) {
  const r = random(seed * 7919 + 13), g = Array.from({ length: px * py }, r)
  const at = (i, j) => g[(((j % py) + py) % py) * px + (((i % px) + px) % px)]
  return (x, y) => {
    const i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j
    const s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v)
    return mix(mix(at(i, j), at(i + 1, j), s), mix(at(i, j + 1), at(i + 1, j + 1), s), t)
  }
}
// fbm(x, y) with x, y in tiles (repeats every 1).
function fbm(seed, px, py, oct = 5) {
  const n = Array.from({ length: oct }, (_, o) => tiled(seed + o * 31, px * 2 ** o, py * 2 ** o))
  return (x, y) => {
    let v = 0, amp = 0.5, sum = 0
    for (let o = 0; o < oct; o++) { v += amp * n[o](x * px * 2 ** o, y * py * 2 ** o); sum += amp; amp *= 0.5 }
    return v / sum
  }
}

export function particles(sharp) {
  // A picture from f(x, y) in -1..1 giving [grey, alpha], w x h, dithered so soft glows never band.
  const raw = (w, h, f) => {
    const buf = Buffer.alloc(w * h * 4), r = random(7)
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const [g, a] = f(((i + 0.5) / w) * 2 - 1, ((j + 0.5) / h) * 2 - 1)
      const o = (j * w + i) * 4, c = Math.round(clamp(g) * 255)
      buf[o] = buf[o + 1] = buf[o + 2] = c
      buf[o + 3] = a <= 0 ? 0 : Math.round(clamp(a + (r() - 0.5) / 255) * 255)
    }
    return buf
  }
  const png = (buf, w, h) => sharp(buf, { raw: { width: w, height: h, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  const paint = (w, h, f) => png(raw(w, h, f), w, h)
  const round = (f, from = 0.8) => (x, y) => { const [g, a] = f(x, y); return [g, a * (1 - smooth(from, 0.98, Math.hypot(x, y)))] }
  const svg = (size, body, defs = '') => sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="-50 -50 100 100"><defs>${blur('b1', 0.5)}${blur('b2', 1.6)}${blur('b3', 3.6)}${defs}</defs>${body}</svg>`)).png({ compressionLevel: 9 }).toBuffer()
  const blur = (id, d) => `<filter id="${id}" x="-60" y="-60" width="120" height="120" filterUnits="userSpaceOnUse"><feGaussianBlur stdDeviation="${d}"/></filter>`
  // The same marks three times: a wide glow, a tight glow and the crisp shape.
  const glowing = (marks, wide = 0.45, tight = 0.6) => `<g opacity="${wide}" filter="url(#b3)">${marks}</g><g opacity="${tight}" filter="url(#b2)">${marks}</g>${marks}`
  // Sixteen frames as a 4 x 4 sheet of 256 pixel cells.
  const sheet = async (frame) => {
    const layers = []
    for (let k = 0; k < 16; k++) layers.push({ input: await frame(k), left: (k % 4) * 256, top: Math.floor(k / 4) * 256 })
    return sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(layers).png({ compressionLevel: 9 }).toBuffer()
  }

  // ── Light ──────────────────────────────────────────────────────────────────────────────────
  // A twinkle: four needle arms thinning to a point, four short ones between, a hot core.
  const star = () => paint(512, 512, round((x, y) => {
    const ax = Math.abs(x), ay = Math.abs(y), d = Math.hypot(x, y)
    const arm = (l, c, len, w) => l > len ? 0 : (1 - l / len) ** 1.1 * Math.exp(-c / (w * (1 - l / len) ** 1.6 + 0.0035))
    const u = Math.abs(x + y) * 0.7071, v = Math.abs(x - y) * 0.7071
    const rays = Math.max(arm(ax, ay, 0.96, 0.05), arm(ay, ax, 0.96, 0.05)) + 0.6 * Math.max(arm(u, v, 0.42, 0.03), arm(v, u, 0.42, 0.03))
    return [1, rays + gauss(d, 0.085) + 0.38 * gauss(d, 0.2) + 0.1 * gauss(d, 0.46)]
  }, 0.86))
  // A spark: a pinpoint with a little cross of light.
  const spark = () => paint(256, 256, round((x, y) => {
    const d = Math.hypot(x, y)
    const arm = (l, c) => Math.max(0, 1 - l / 0.8) ** 2 * Math.exp(-c / (0.03 * (1 - l) + 0.006))
    return [1, 1.2 * gauss(d, 0.17) + 0.4 * gauss(d, 0.36) + 0.75 * Math.max(arm(Math.abs(x), Math.abs(y)), arm(Math.abs(y), Math.abs(x)))]
  }, 0.7))
  // An ember: a ragged glowing coal, white hot inside, its skin darker and cracked.
  const ember = () => {
    const n = fbm(5, 7, 7, 4), c = fbm(9, 7, 7, 3)
    return paint(256, 256, round((x, y) => {
      const d = Math.hypot(x, y), edge = 0.36 + 0.42 * (n(x * 0.5 + 0.5, y * 0.5 + 0.5) - 0.5)
      const body = 1 - smooth(edge - 0.05, edge + 0.03, d)
      const crack = 1 - smooth(0.02, 0.09, Math.abs(c(x * 0.9 + 0.5, y * 0.9 + 0.5) - 0.5))
      const heat = Math.max(0.5, 1.12 - d / edge * 0.52 + 0.4 * crack * smooth(0.1, 0.3, d))
      return [mix(1, heat, body), Math.max(body, 0.62 * gauss(d, 0.42)) + 0.14 * gauss(d, 0.7)]
    }, 0.6))
  }
  // A halo ring: a fine bright line with a soft glow either side and a faint one inside it. (The
  // bright line sits at 0.74 of the half-width: client/Auras flatRing sizes by it.)
  const ring = () => paint(512, 512, round((x, y) => {
    const d = Math.hypot(x, y) - 0.74
    return [1, gauss(d, 0.03) + 0.45 * gauss(d, 0.075) + 0.2 * gauss(d, 0.15) + 0.28 * gauss(d + 0.13, 0.014)]
  }, 0.88))
  // A shockwave: a sharp front, and torn streaks of air dragged out behind it.
  const shock = () => {
    const n = fbm(21, 40, 3, 3), m = fbm(25, 9, 2, 3)
    return paint(512, 512, round((x, y) => {
      const d = Math.hypot(x, y), a = Math.atan2(y, x) / TAU + 0.5, front = 0.82
      const wake = d < front ? smooth(0.22, front, d) ** 2 * (0.25 + 1.1 * smooth(0.4, 0.75, n(a, d * 0.5)) * m(a, d * 0.3)) : 0
      return [1, gauss(d - front, 0.022) + 0.4 * gauss(d - front, 0.06) + 0.75 * wake]
    }, 0.9))
  }
  // A nebula: folded gas, brighter along its ridges, with a few far stars in it.
  const nebula = () => {
    const w1 = fbm(41, 3, 3, 5), w2 = fbm(47, 3, 3, 5), n = fbm(53, 4, 4, 6), r = random(88)
    const stars = Array.from({ length: 34 }, () => { const a = r() * TAU, d = 0.12 + 0.62 * Math.sqrt(r()); return [Math.cos(a) * d, Math.sin(a) * d, 0.005 + 0.007 * r(), 0.5 + 0.5 * r()] })
    return paint(512, 512, round((x, y) => {
      const u = x * 0.5 + 0.5, v = y * 0.5 + 0.5, d = Math.hypot(x, y), th = Math.atan2(y, x) + d * 1.8
      const wx = u + 0.42 * (w1(u, v) - 0.5), wy = v + 0.42 * (w2(u, v) - 0.5)
      const ridge = 1 - Math.abs(n(wx, wy) - 0.5) * 5.5
      const gas = clamp(0.62 * (n(wx + 0.3, wy) - 0.28) * 1.7 + 0.5 * Math.max(0, ridge) ** 2)
      const arms = 0.7 + 0.3 * Math.cos(th * 2)
      let s = 0
      for (const [sx, sy, sr, sb] of stars) { const q = Math.hypot(x - sx, y - sy); if (q < 0.06) s = Math.max(s, sb * (gauss(q, sr) + 0.25 * gauss(q, sr * 2.6))) }
      const a = gas * arms * (1 - smooth(0.3, 0.92, d + 0.22 * (w1(v, u) - 0.5)))
      return [mix(0.66 + 0.34 * clamp(ridge), 1, clamp(s * 2)), a + s * (1 - smooth(0.6, 0.86, d))]
    }))
  }

  // ── Fire, smoke, lightning (4 x 4 sheets) ──────────────────────────────────────────────────
  // A tongue of flame licking upwards: sixteen frames that loop. White hot low in the middle, greyer
  // (so deeper in colour) towards its ragged edge and tip.
  const flame = () => {
    const n = fbm(61, 3, 3, 4), fine = fbm(67, 5, 5, 3)
    return sheet((k) => paint(256, 256, (x, y) => {
      const h = (0.86 - y) / 1.72, t = k / 16 // h: 0 at the foot, 1 at the tip
      if (h < 0 || h > 1) return [1, 0]
      const sway = 0.62 * h * (n(0.2, h * 0.45 + t) - 0.5)
      // A drop's outline: round at the foot, widest a quarter of the way up, drawn out to the tip.
      const wide = 0.5 * (h < 0.26 ? Math.sqrt(1 - ((0.26 - h) / 0.26) ** 2) : (1 - (h - 0.26) / 0.74) ** 0.85)
      const q = Math.abs(x - sway) / Math.max(0.015, wide)
      // Licks torn out of its sides, more of them the higher it goes, streaming upwards.
      const torn = (n(x * 0.7 + 0.5, h * 0.75 + t) - 0.5) * 2.1 * (0.3 + h) + (fine(x * 0.8 + 0.5, h * 0.9 + t * 2) - 0.5) * 1.1 * h
      const heat = 1 - q + torn * smooth(0.02, 0.3, h)
      const inner = heat - 0.55 * h - 0.5 * (fine(x * 0.6 + 0.3, h * 0.6 + t) - 0.5)
      return [0.46 + 0.54 * smooth(0.12, 0.62, inner), smooth(0, 0.26, heat) * (1 - smooth(0.9, 1, h)) * (1 - smooth(0.78, 0.96, Math.abs(x)))]
    }))
  }
  // Sixteen crackles of electricity, each its own jagged bolt with finer and finer forks.
  const arc = () => sheet((k) => {
    const r = random(900 + k * 77)
    const paths = []
    const bolt = (x0, y0, x1, y1, width, depth) => {
      let p = [[x0, y0], [x1, y1]], jag = Math.hypot(x1 - x0, y1 - y0) * 0.17
      for (let s = 0; s < 5; s++) {
        const q = [p[0]]
        for (let i = 1; i < p.length; i++) {
          const [ax, ay] = p[i - 1], [bx, by] = p[i], l = Math.hypot(bx - ax, by - ay) || 1, o = (r() - 0.5) * 2 * jag
          q.push([(ax + bx) / 2 - (by - ay) / l * o, (ay + by) / 2 + (bx - ax) / l * o], [bx, by])
        }
        p = q; jag *= 0.52
      }
      for (let i = 1; i < p.length; i++) paths.push([p[i - 1], p[i], width * (1 - 0.75 * i / p.length)])
      if (depth > 0) for (let b = 0; b < depth + 1; b++) {
        const i = 4 + Math.floor(r() * (p.length * 0.65)), a = Math.atan2(y1 - y0, x1 - x0) + (r() < 0.5 ? -1 : 1) * (0.45 + r() * 0.6), l = Math.hypot(x1 - x0, y1 - y0) * (0.22 + r() * 0.2)
        bolt(p[i][0], p[i][1], p[i][0] + Math.cos(a) * l, p[i][1] + Math.sin(a) * l, width * 0.5, depth - 1)
      }
    }
    const a = r() * TAU
    bolt(Math.cos(a) * 36, Math.sin(a) * 36, -Math.cos(a) * 36, -Math.sin(a) * 36, 2, 2)
    const g = `<g stroke="#fff" stroke-linecap="round" fill="none">${paths.map(([p, q, w]) => `<path d="M${f2(p[0])} ${f2(p[1])}L${f2(q[0])} ${f2(q[1])}" stroke-width="${f2(w)}"/>`).join('')}</g>`
    return svg(256, `<g opacity=".55" filter="url(#b3)">${g}</g><g opacity=".9" filter="url(#b1)">${g}</g>${g}`)
  })

  // ── Lava ───────────────────────────────────────────────────────────────────────────────────
  // In their own colours: [r, g, b, a] in 0..1 from f(x, y).
  const colour = (w, h, f) => {
    const buf = Buffer.alloc(w * h * 4), r = random(19)
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const c = f(((i + 0.5) / w) * 2 - 1, ((j + 0.5) / h) * 2 - 1), o = (j * w + i) * 4, d = (r() - 0.5) / 255
      for (let k = 0; k < 4; k++) buf[o + k] = Math.round(clamp(c[k] + (c[3] > 0 ? d : 0)) * 255)
    }
    return png(buf, w, h)
  }
  // Heat 0..1 to its colour: black red, orange, yellow, nearly white.
  const HEAT = [[0, 0.1, 0.02, 0.02], [0.3, 0.55, 0.05, 0.01], [0.55, 1, 0.26, 0.02], [0.8, 1, 0.62, 0.12], [1, 1, 0.93, 0.62]]
  const heat = (t) => {
    const q = clamp(t)
    let i = 0
    while (i < HEAT.length - 2 && q > HEAT[i + 1][0]) i++
    const [a, b] = [HEAT[i], HEAT[i + 1]], f = (q - a[0]) / (b[0] - a[0])
    return [1, 2, 3].map((k) => a[k] + (b[k] - a[k]) * f)
  }
  // A pool of lava skinned over: plates of black crust adrift on it, the seams white hot in the middle
  // and dying to red at the pool's ragged edge.
  const lavacrust = () => {
    const r = random(1931), warp = fbm(5, 4, 4, 4), rough = fbm(9, 9, 9, 5), edge = fbm(23, 5, 5, 4)
    const pts = []
    for (let tries = 0; pts.length < 62 && tries < 9000; tries++) {
      const p = [r() * 2.2 - 1.1, r() * 2.2 - 1.1], gap = 0.13 + 0.13 * Math.hypot(p[0], p[1])
      if (pts.every((q) => Math.hypot(q[0] - p[0], q[1] - p[1]) > gap)) pts.push([...p, r()])
    }
    return colour(1024, 1024, (x0, y0) => {
      const u = x0 / 2 + 0.5, v = y0 / 2 + 0.5, d = Math.hypot(x0, y0)
      const rim = 0.74 + 0.34 * (edge(u, v) - 0.5)
      if (d > rim + 0.2) return [0, 0, 0, 0]
      const x = x0 + (warp(u, v) - 0.5) * 0.22, y = y0 + (warp(v + 0.37, u + 0.61) - 0.5) * 0.22
      let a = 9, b = 9, near = pts[0], next = pts[0]
      for (const p of pts) { const q = Math.hypot(p[0] - x, p[1] - y); if (q < a) { b = a; next = near; a = q; near = p } else if (q < b) { b = q; next = p } }
      const seam = (b * b - a * a) / (2 * Math.hypot(near[0] - next[0], near[1] - next[1])) // how far from the crack
      const wide = 0.012 + 0.03 * (1 - smooth(0.1, 0.75, d)), hot = 1.05 - 0.75 * (d / rim) ** 1.6
      const lava = 1 - smooth(wide * 0.55, wide, seam), glow = Math.exp(-Math.max(0, seam - wide) / 0.028) * hot
      const grit = rough(u, v), stone = 0.07 + 0.13 * (grit - 0.3) + 0.05 * near[2] + 0.09 * gauss(seam - wide - 0.012, 0.008)
      const L = heat(hot * (0.72 + 0.5 * (grit - 0.5) + 0.25 * (1 - seam / wide)))
      const rgb = [0, 1, 2].map((k) => (stone * [1.05, 0.95, 1][k] + glow * [0.62, 0.13, 0.01][k]) * (1 - lava) + L[k] * lava)
      return [...rgb, 1 - smooth(rim - 0.05, rim + 0.015, d + 0.1 * (grit - 0.5))]
    })
  }
  // A thread of falling lava, repeating down its length: a white hot core in ropes of orange, flecks of
  // dark skin riding on it, its sides torn.
  const lavafall = () => {
    const ropes = fbm(71, 5, 1, 4), torn = fbm(83, 2, 5, 4), skin = fbm(97, 5, 3, 4)
    return colour(512, 512, (x, y) => {
      const u = x / 2 + 0.5, v = y / 2 + 0.5
      const mid = 0.1 * Math.sin((v + 0.1) * TAU), wide = 0.46 + 0.5 * (torn(x < mid ? 0.2 : 0.7, v) - 0.5)
      const q = Math.abs(x - mid) / wide
      const body = 1 - smooth(0.86, 1, q), glow = 0.4 * Math.exp(-Math.max(0, q - 0.9) * 3.4) * (1 - smooth(0.7, 0.97, Math.abs(x)))
      const t = 1.02 - 0.5 * q ** 1.5 + 0.85 * (ropes(u, v) - 0.5) - 0.55 * smooth(0.6, 0.78, skin(u, v))
      const c = heat(t), a = Math.max(body, glow)
      return [0, 1, 2].map((k) => c[k] * body + [1, 0.3, 0.03][k] * (1 - body)).concat(a)
    })
  }

  // ── Things ─────────────────────────────────────────────────────────────────────────────────
  // A curl of wind: fine strands of air running together round a spiral, thinning to nothing.
  const wisp = () => {
    const strands = [[0, 0.03, 0.9], [-3.6, 0.014, 0.6], [3.4, 0.017, 0.7], [6.6, 0.009, 0.5], [-6.8, 0.008, 0.42], [9.4, 0.006, 0.36]]
    const S = 512, A = new Float32Array(S * S)
    strands.forEach(([off, w, o], s) => {
      for (let i = 0; i < 900; i++) {
        const f = i / 900, from = 0.03 * s, env = Math.sin(Math.PI * clamp((f - from) / (0.97 - 2 * from))) ** 0.8
        const a = -Math.PI * 0.95 + f * Math.PI * 2.5, r = 37 - f * 29 + off * Math.sin(Math.PI * (0.12 + f * 0.8)) * (1 - f * 0.55)
        const cx = (Math.cos(a) * r - (1 - f) * 4) / 50, cy = Math.sin(a) * r * 0.82 / 50, wide = w * (0.3 + 0.9 * env), R = Math.ceil(wide * 4.2 * S / 2)
        const pi = Math.round((cx + 1) / 2 * S), pj = Math.round((cy + 1) / 2 * S)
        for (let j = Math.max(0, pj - R); j <= Math.min(S - 1, pj + R); j++) for (let q = Math.max(0, pi - R); q <= Math.min(S - 1, pi + R); q++) {
          const d = Math.hypot((q + 0.5) / S * 2 - 1 - cx, (j + 0.5) / S * 2 - 1 - cy)
          A[j * S + q] = Math.max(A[j * S + q], o * env * (0.8 * gauss(d, wide) + 0.26 * gauss(d, wide * 2.2)))
        }
      }
    })
    return paint(S, S, round((x, y) => [1, A[Math.floor((y + 1) / 2 * S) * S + Math.floor((x + 1) / 2 * S)]], 0.88))
  }
  // A snow crystal: tapering arms with feathered side branches and a cut hexagon at its heart.
  const snowflake = () => {
    const hex = (r, turn = 0) => Array.from({ length: 6 }, (_, k) => `${f2(Math.sin((k + turn) * TAU / 6) * r)},${f2(-Math.cos((k + turn) * TAU / 6) * r)}`).join(' ')
    let arm = '<path d="M-1.5 0L-.45 -42L0 -44L.45 -42L1.5 0Z" fill="#fff"/>'
    for (const [at, len, w] of [[12, 7, 1.5], [18, 12.5, 1.6], [25, 10, 1.4], [31.5, 6.5, 1.1], [37, 3.4, 0.9]]) for (const s of [-1, 1]) {
      const dx = s * Math.sin(TAU / 6) * len, dy = -Math.cos(TAU / 6) * len
      arm += `<path d="M0 ${-at}l${f2(dx)} ${f2(dy)}" stroke="#fff" stroke-width="${w}" stroke-linecap="round"/>`
      if (len > 9) for (const f of [0.45, 0.72]) arm += `<path d="M${f2(dx * f)} ${f2(-at + dy * f)}l0 ${f2(-len * 0.26)}M${f2(dx * f)} ${f2(-at + dy * f)}l${f2(s * len * 0.24)} ${f2(len * 0.13)}" stroke="#fff" stroke-width=".85" stroke-linecap="round"/>`
    }
    const marks = [0, 60, 120, 180, 240, 300].map((d) => `<g transform="rotate(${d})">${arm}</g>`).join('') + `<polygon points="${hex(10, 0.5)}" fill="none" stroke="#fff" stroke-width="1.1"/><polygon points="${hex(6)}" fill="#fff"/><polygon points="${hex(3)}" fill="#cfcfcf"/>`
    return svg(512, `<g opacity=".32" filter="url(#b3)">${marks}</g><g opacity=".45" filter="url(#b2)">${marks}</g>${marks}`)
  }
  // A cut gem: eight facets each catching the light differently, with a fine flare across it.
  const shard = () => {
    const T = [0, -34], B = [0, 34], ring2 = [[-19, -3], [-7, 1.5], [8, 2.5], [19, -2]], g = ['#dcdcdc', '#ffffff', '#b9b9b9', '#a6a6a6', '#efefef', '#8f8f8f']
    let gem = ''
    for (let i = 0; i < 3; i++) {
      const [a, b] = [ring2[i], ring2[i + 1]]
      gem += `<path d="M${T}L${a}L${b}Z" fill="${g[i]}"/><path d="M${B}L${a}L${b}Z" fill="${g[i + 3]}"/>`
    }
    const edge = `<path d="M${T}L${ring2[0]}L${B}L${ring2[3]}Z M${T}L${ring2[1]}L${B}M${T}L${ring2[2]}L${B}M${ring2.join('L')}" fill="none" stroke="#fff" stroke-width=".7" stroke-linejoin="round"/>`
    const flare = '<path d="M0 -17Q.6 -.6 12 0Q.6 .6 0 17Q-.6 .6 -12 0Q-.6 -.6 0 -17Z" transform="translate(-11 -15)" fill="#fff"/>'
    return svg(512, `<g opacity=".45" filter="url(#b3)">${gem}</g>${gem}${edge}<g filter="url(#b1)" opacity=".95">${flare}</g>`)
  }
  // A drop of water: a bright rim, a clearer middle, light gathered at the bottom and a glint.
  const drop = () => svg(256, `<g opacity=".4" filter="url(#b2)"><path d="${DROP}" fill="#fff"/></g><path d="${DROP}" fill="url(#dg)"/><path d="${DROP}" fill="none" stroke="#fff" stroke-width="2" opacity=".85"/><path d="M-13 22Q0 38 13 22Q0 31 -13 22Z" fill="#fff" filter="url(#b1)"/><ellipse cx="-8.5" cy="7" rx="2.8" ry="7.5" transform="rotate(16 -8.5 7)" fill="#fff"/><circle cx="-10.5" cy="19" r="1.7" fill="#fff"/>`,
    '<radialGradient id="dg" cx="0" cy="8" r="34" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#e8e8e8" stop-opacity=".45"/><stop offset=".6" stop-color="#d6d6d6" stop-opacity=".7"/><stop offset="1" stop-color="#fff" stop-opacity=".95"/></radialGradient>')
  const DROP = 'M0 -42C3 -26 21 -6 21 15C21 29 12 38 0 38C-12 38 -21 29 -21 15C-21 -6 -3 -26 0 -42Z'
  // A feather: a full vane of fine barbs either side of a bent quill, with a few splits, downy at its foot.
  const feather = () => {
    const r = random(31), spine = (f) => [Math.sin(f * 1.9) * 7 - 3, 44 - f * 76]
    let vane = '', lines = ''
    for (const s of [-1, 1]) {
      let gap = 0
      for (let i = 0; i < 92; i++) {
        const f = 0.13 + 0.86 * i / 91, [x, y] = spine(f)
        if (r() < 0.05) gap = 2
        // (Barbs sweep up: the outline is shaped by where each one ends, so the tip closes to a point.)
        const lift = Math.min(10 + 3 * f, (1 - f) * 72), end = clamp((f + lift / 76 - 0.14) / 0.88)
        const w = (s < 0 ? 15 : 11.5) * Math.sin(Math.PI * end ** 0.8) ** 0.7 * (gap-- > 0 ? 0.62 : 1) * (0.95 + 0.07 * r())
        const g = Math.round(mix(178, 255, clamp(0.35 + 0.65 * f - (s > 0 ? 0.16 : 0) + 0.15 * r())))
        const d = `M${f2(x)} ${f2(y)}Q${f2(x + s * w * 0.6)} ${f2(y - lift * 0.28)} ${f2(x + s * w)} ${f2(y - lift)}`
        vane += `<path d="${d}" stroke="rgb(${g},${g},${g})" stroke-width="1.35"/>`
        if (i % 7 === 0) lines += `<path d="${d}" stroke="#fff" stroke-width=".35" opacity=".8"/>`
      }
    }
    for (let i = 0; i < 16; i++) { const [x, y] = spine(0.07 + 0.09 * r()), s = r() < 0.5 ? -1 : 1; vane += `<path d="M${f2(x)} ${f2(y)}q${f2(s * 5)} ${f2(-1 + 3 * r())} ${f2(s * (6 + 4 * r()))} ${f2(-5 + 7 * r())}" stroke="#e4e4e4" stroke-width=".5" opacity=".7"/>` }
    const quill = Array.from({ length: 30 }, (_, i) => spine(i / 30).map(f2).join(' ')).join('L')
    const all = `<g fill="none" stroke-linecap="round">${vane}${lines}<path d="M${quill}" stroke="#fff" stroke-width="1.5"/></g>`
    return svg(512, `<g opacity=".35" filter="url(#b3)">${all}</g>${all}`)
  }
  // A soap bubble keeps its own colours: bands of film sliding round it, a window's reflection at
  // the top left and its echo at the bottom right.
  const bubble = () => {
    const n = fbm(71, 3, 3, 4), r = random(7), S = 512, buf = Buffer.alloc(S * S * 4)
    for (let j = 0; j < S; j++) for (let i = 0; i < S; i++) {
      const x = ((i + 0.5) / S) * 2 - 1, y = ((j + 0.5) / S) * 2 - 1, d = Math.hypot(x, y) / 0.93, o = (j * S + i) * 4
      if (d > 1.02) continue
      const flow = n(x * 0.4 + 0.5, y * 0.4 + 0.5), t = (d * d * 1.5 + flow * 1.3 + y * 0.35) * TAU
      const film = [0.72 + 0.28 * Math.cos(t), 0.72 + 0.28 * Math.cos(t - 2.1), 0.78 + 0.22 * Math.cos(t + 2.1)]
      const rim = smooth(0.55, 0.985, d) ** 2.2, edge = 1 - smooth(0.985, 1.012, d)
      const a1 = Math.atan2(y, x), pane = gauss(d - 0.74, 0.075) * gauss(a1 + 2.3, 0.3), echo = gauss(d - 0.8, 0.05) * gauss(a1 - 0.8, 0.26)
      const hi = Math.max(smooth(0.3, 0.7, pane), 0.6 * smooth(0.25, 0.8, echo), gauss(Math.hypot(x + 0.23, y + 0.62), 0.035))
      const a = clamp(0.06 + 0.16 * flow * smooth(0.1, 0.7, d) + 0.78 * rim + hi) * edge
      film.forEach((c, k) => { buf[o + k] = Math.round(clamp(c + (1 - c) * hi) * 255) })
      buf[o + 3] = Math.round(clamp(a + (r() - 0.5) / 255) * 255)
    }
    return png(buf, S, S)
  }
  // A gold coin turning over (sixteen frames that loop): a milled rim, a raised star, a thick edge.
  const pentagram = Array.from({ length: 10 }, (_, i) => { const a = i * TAU / 10, q = i % 2 ? 7.5 : 18; return `${f2(Math.sin(a) * q)} ${f2(-Math.cos(a) * q)}` }).join('L')
  const coin = () => sheet((k) => {
    const a = (k / 16) * TAU, c = Math.cos(a), sx = Math.max(0.05, Math.abs(c)), thick = Math.sin(a) * 6, lit = 0.5 + 0.5 * Math.sin(a + 0.8)
    const face = Math.round(mix(196, 255, lit)), low = Math.round(mix(140, 200, lit))
    const mill = Array.from({ length: 40 }, (_, i) => { const q = i * TAU / 40; return `M${f2(Math.sin(q) * 33)} ${f2(Math.cos(q) * 33)}L${f2(Math.sin(q) * 36)} ${f2(Math.cos(q) * 36)}` }).join('')
    const disc = (x, fill) => `<ellipse cx="${f2(x)}" cy="0" rx="${f2(37 * sx)}" ry="37" fill="${fill}"/>`
    let edge = ''
    for (let s = 0; s <= 6; s++) edge += disc(-thick * (s / 6 - 0.5), s % 2 ? '#8a8a8a' : '#a2a2a2')
    return svg(256, `${edge}<g transform="translate(${f2(thick * 0.5)} 0) scale(${f2(sx)} 1)"><circle r="37" fill="rgb(${low},${low},${low})"/><path d="${mill}" stroke="#777" stroke-width="1.6"/><circle r="31" fill="rgb(${face},${face},${face})"/><circle r="28" fill="none" stroke="#999" stroke-width="1.4"/><path d="M${pentagram}Z" transform="translate(1.2 1.4)" fill="#808080"/><path d="M${pentagram}Z" fill="#fff"/><path d="M-25 -16A30 30 0 0 1 -4 -29" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".9"/></g>`)
  })
  // A slip of confetti tumbling over (sixteen frames that loop), its back in shade, curled a little.
  const confetti = () => sheet((k) => {
    const a = (k / 16) * TAU, c = Math.cos(a), h = 34 * Math.max(0.06, Math.abs(c)), bend = Math.sin(a) * 9, g = c > 0 ? [255, 214] : [186, 150]
    return svg(256, `<g transform="rotate(${f2(24 + 16 * Math.sin(a))})"><path d="M-15 ${f2(-h)}Q0 ${f2(-h - bend)} 15 ${f2(-h)}L15 ${f2(h)}Q0 ${f2(h - bend)} -15 ${f2(h)}Z" fill="url(#cg)"/></g>`, `<linearGradient id="cg" x1="-1" y1="0" x2="1" y2="1"><stop offset="0" stop-color="rgb(${g[0]},${g[0]},${g[0]})"/><stop offset="1" stop-color="rgb(${g[1]},${g[1]},${g[1]})"/></linearGradient>`)
  })

  // ── Beams ──────────────────────────────────────────────────────────────────────────────────
  const side = (x) => 1 - smooth(0.7, 1, Math.abs(x))
  // A plain round moon, its edge just soft enough to have no steps (Eclipse).
  const moon = () => paint(256, 256, (x, y) => [1, 1 - smooth(0.86, 0.94, Math.hypot(x, y))])
  // Lightning: a white-hot wire in a glow.
  const beam = () => paint(128, 64, (x) => [1, side(x) * (gauss(x, 0.075) + 0.5 * gauss(x, 0.2) + 0.22 * gauss(x, 0.55))])
  // The rings round the body: a bright thread with finer ones winding about it, light running along.
  const ribbon = () => {
    const n = fbm(81, 2, 6, 4)
    return paint(256, 512, (x, y) => {
      const v = (y + 1) / 2, run = 0.7 + 0.3 * Math.cos(v * TAU * 2) ** 2
      const t1 = 0.34 * Math.sin(v * TAU), t2 = -0.34 * Math.sin(v * TAU + 0.7)
      const a = gauss(x, 0.09) * 1.05 + 0.42 * gauss(x, 0.24) + 0.16 * gauss(x, 0.52) + 0.55 * run * (gauss(x - t1, 0.032) + gauss(x - t2, 0.026)) + 0.2 * gauss(x, 0.5) * smooth(0.5, 0.72, n(x * 0.5 + 0.5, v))
      return [0.84 + 0.16 * gauss(x, 0.14), a * side(x)]
    })
  }
  // A shaft of light: a soft core, long rays of different brightness, gone at both sides.
  const pillar = () => {
    const n = fbm(91, 16, 2, 3), m = fbm(95, 6, 3, 4)
    return paint(256, 512, (x, y) => {
      const v = (y + 1) / 2, u = x * 0.5 + 0.5
      return [1, side(x) * (0.42 * gauss(x, 0.2) + 0.4 * gauss(x, 0.55) * (0.35 + 1.3 * smooth(0.35, 0.72, n(u, v))) + 0.12 * gauss(x, 0.6) * m(u, v))]
    })
  }
  // One point of a crown: a tall cut jewel on a collar, light caught down one side.
  const spike = () => svg(512, glowing('<path d="M0 -42L-11 20L0 32L11 20Z" fill="#bdbdbd"/>', 0.6, 0.5) + '<path d="M0 -42L-11 20L-2.5 25Z" fill="#fff"/><path d="M0 -42L-2.5 25L5 22Z" fill="#dedede"/><path d="M0 -42L5 22L11 20Z" fill="#a4a4a4"/><path d="M-11 20L-2.5 25L0 32Z" fill="#cfcfcf"/><path d="M-2.5 25L5 22L0 32Z" fill="#f2f2f2"/><path d="M5 22L11 20L0 32Z" fill="#8c8c8c"/><path d="M0 -42L-11 20L0 32L11 20Z" fill="none" stroke="#fff" stroke-width=".9" stroke-linejoin="round"/>')

  // ── The rings on the ground ────────────────────────────────────────────────────────────────
  // Each lies flat round the feet, its bright line at 0.74 of the half-width (37 of 50), the pattern
  // the same every 30 degrees: client/Auras turns one copy 30 degrees as the next fades in over it.
  const turned = (marks, n = 12, from = 0) => Array.from({ length: n }, (_, k) => `<g transform="rotate(${from + k * 360 / n})">${marks}</g>`).join('')
  const line = (r, w, o = 1) => `<circle r="${r}" fill="none" stroke="#fff" stroke-width="${w}" opacity="${o}"/>`
  const ground = (marks) => () => svg(1024, glowing(marks, 0.5, 0.45))
  const rings = {
    // Star signs: two fine lines, a band of ticks, stars and dots in turn.
    ringstar: ground(line(37, 0.9) + line(30.5, 0.45, 0.8) + turned('<path d="M0 -37V-35" stroke="#fff" stroke-width=".35"/>', 72) + turned('<path d="M0 -38.8Q.5 -34.4 3.4 -33.8Q.5 -33.2 0 -28.8Q-.5 -33.2 -3.4 -33.8Q-.5 -34.4 0 -38.8Z" fill="#fff"/>') + turned('<circle cy="-33.8" r=".8" fill="#fff"/><path d="M-3.2 -33.8H-1.8M1.8 -33.8H3.2" stroke="#fff" stroke-width=".4"/>', 12, 15)),
    // Fire: tongues licking outwards off a molten line.
    ringfire: ground(line(37, 1.5) + line(33.4, 0.5, 0.7) + turned('<path d="M-6 -36.6C-5 -40 -6.4 -42 -3.4 -45.6C-3.6 -42.4 -1.4 -42.6 -1 -40.2C.4 -41.6 .2 -43 1.6 -44C1.4 -41.4 4.4 -40 3.4 -36.6Z" fill="#fff"/><path d="M5.6 -36.8C5.4 -39 6.6 -39.8 7 -41.4C8 -39.6 8.4 -38.4 7.8 -36.8Z" fill="#fff"/><path d="M-1.5 -33.4Q0 -30 1.5 -33.4Z" fill="#fff" opacity=".8"/>')),
    // Ice: crystals growing out and in from a thin frozen line.
    ringfrost: ground(line(37, 0.7) + turned('<path d="M-1 -37L0 -46L1 -37L0 -26.5Z" fill="#fff"/><path d="M0 -40l3.4 -2.6M0 -40l-3.4 -2.6M0 -42.4l2 -1.6M0 -42.4l-2 -1.6M0 -33.2l2.8 1.8M0 -33.2l-2.8 1.8" stroke="#fff" stroke-width=".55" stroke-linecap="round"/>') + turned('<path d="M-.7 -37L0 -41L.7 -37L0 -32.4Z" fill="#fff"/>', 12, 15) + line(30.4, 0.35, 0.55)),
    // Brass and steel: a gear's teeth, its bolts and the bearing inside.
    ringgear: ground(line(35.6, 2.6) + line(31.4, 0.5, 0.8) + line(28.2, 0.8) + turned('<path d="M-4.4 -36L-3 -42.4H3L4.4 -36Z" fill="#fff"/>') + turned('<circle cy="-29.8" r=".9" fill="#fff"/>', 24) + turned('<path d="M0 -36.4V-34.8" stroke="#555" stroke-width="1.2"/>', 12, 15)),
    // Water: crests curling round it, ripples inside.
    ringwave: ground(line(34.6, 0.9) + line(30.6, 0.5, 0.65) + line(27, 0.35, 0.4) + turned('<path d="M-9.4 -35.4C-5 -35.8 -3.4 -42.6 2.6 -42.4C6 -42.2 6.8 -38.8 4.4 -38C3 -37.6 2.2 -39 3.2 -39.8C.4 -40.2 .6 -36 5 -35.6Z" fill="#fff"/><circle cx="7.4" cy="-41.4" r=".6" fill="#fff"/>')),
    // A storm: lightning running round between two lines.
    ringbolt: ground(line(37, 0.7) + line(29, 0.4, 0.6) + turned('<path d="M-8.7 -31.7L-4.6 -36L-3.6 -32.2L.8 -36.4L1.4 -31.4L5.6 -35.4L6.4 -33L8.7 -31.7" fill="none" stroke="#fff" stroke-width=".8" stroke-linejoin="round"/><path d="M-4.6 -36L-5.4 -42.6L-3.4 -40.4L-3 -45.2" fill="none" stroke="#fff" stroke-width=".6" stroke-linejoin="round"/>')),
    // A road: white dashes between its two edge lines.
    ringroad: ground(line(41.6, 0.8) + line(32.4, 0.8) + turned('<path d="M-5 -36.66A37 37 0 0 1 5 -36.66" fill="none" stroke="#fff" stroke-width="1.7"/>')),
    // Petals laid round a fine line.
    ringpetal: ground(line(37, 0.6) + line(29.4, 0.35, 0.6) + turned('<path d="M0 -29.6C-5.4 -34 -5 -41.4 -1.4 -44.6L0 -42.8L1.4 -44.6C5 -41.4 5.4 -34 0 -29.6Z" fill="#fff" opacity=".85"/><path d="M0 -31V-39" stroke="#777" stroke-width=".4"/>') + turned('<circle cy="-34.6" r=".9" fill="#fff"/>', 12, 15)),
  }

  return {
    star: { make: star }, spark: { make: spark }, ember: { make: ember }, ring: { make: ring }, shock: { make: shock }, nebula: { make: nebula },
    flame: { make: flame, grid: 4 }, arc: { make: arc, grid: 4 },
    wisp: { make: wisp }, snowflake: { make: snowflake }, shard: { make: shard }, drop: { make: drop }, feather: { make: feather }, bubble: { make: bubble },
    lavacrust: { make: lavacrust }, lavafall: { make: lavafall },
    coin: { make: coin, grid: 4 }, confetti: { make: confetti, grid: 4 },
    moon: { make: moon }, beam: { make: beam }, ribbon: { make: ribbon }, pillar: { make: pillar }, spike: { make: spike },
    ...Object.fromEntries(Object.entries(rings).map(([k, make]) => [k, { make }])),
  }
}
