// Pictures for driving in the wet: a puddle lying in the road and the sheet of water a tire throws
// out of it (client/WetRoads), and the drops that run over a car's glass (client/RainGlass).
// Drawn white or grey, so the game tints them with the sky.

export function wet({ pixels, downBeam, tileFbm, fbmOf, noise2, smooth }) {
  let s = 1
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647

  // A puddle from above: the sky lying in it, broken by nothing but slow changes of tone, over a damp
  // dark skirt that runs out unevenly into the dry road. No edge anywhere, only a quick fade.
  const puddle = (off) => () => {
    const lay = fbmOf(noise2(off)), tone = fbmOf(noise2(off + 9))
    return pixels(512, (x, y) => {
      const d = Math.hypot(x, y)
      // (How deep it lies: noise with slow lobes and bays, sinking to nothing well inside the picture. Water
      // gathers where it's lowest, so a small pool or two can lie apart from the big one.)
      const low = 1.75 * (lay(x * 1.9 + 9, y * 1.9 + 9, 4) - 0.5) + 0.62 - d * d * 0.95
      const water = smooth(0.14, 0.4, low) * (0.62 + 0.38 * smooth(0.25, 0.7, 1.75 * (lay(x * 1.9 + 9, y * 1.9 + 9, 2) - 0.5) + 0.62 - d * d * 0.95)), damp = smooth(-0.12, 0.26, low)
      const away = 1 - smooth(0.82, 0.98, Math.max(Math.abs(x), Math.abs(y)))
      const sky = 0.4 + 0.3 * (tone(x * 0.8 + 4, y * 1.9 + 4, 1) - 0.5) 
      const alpha = Math.max(water * 0.72, damp * 0.4) * away
      const c = 0.1 + (sky - 0.1) * water
      return [c, c, c, alpha]
    })
  }

  // Water thrown up off a tire: a low torn sheet, thickest at its foot, breaking into fingers and then
  // drops at its top. It stands on the picture's middle, which is where the game puts it down, so none of it
  // hangs below the road.
  const watersheet = () => {
    const tear = fbmOf(noise2(2210)), body = fbmOf(noise2(2240)), FOOT = 0.1, TALL = 1.65
    const drops = []
    s = 4021
    for (let i = 0; i < 260; i++) {
      const q = (rnd() + rnd() - 1) * 1.05, h = 0.25 + 1.25 * Math.pow(rnd(), 1.1) * (1 - 0.55 * q * q)
      drops.push([q * (0.4 + 0.5 * h), FOOT - h / TALL, 0.0035 + 0.013 * rnd() ** 3, (0.25 + 0.6 * rnd()) * (1.15 - h * 0.55), q * 0.9])
    }
    return pixels(512, (x, y) => {
      const h = (FOOT - y) * TALL // up from the road
      // (It leaves along a stretch of road, not from a point, and leans out as it climbs.)
      const q = x / (0.42 + 0.42 * Math.max(h, 0))
      const reach = (0.35 + 0.95 * tear(q * 2.2 + 20, 3 + h * 0.5, 4)) * (1 - 0.75 * q * q)
      const strand = 0.35 + 0.65 * smooth(0.3, 0.68, body(q * 5 + 30, h * 1.3 + 7, 5))
      let k = 0.62 * strand * (1 - smooth(reach * 0.1, Math.max(reach, 0.02), h)) * (1 - smooth(0.45, 1, Math.abs(q))) * smooth(-0.1, 0.12, h)
      for (const [px, py, r, o, t] of drops) {
        // (Each a little longer the way it's flying.)
        const dx = x - px, dy = y - py
        if (Math.abs(dx) > 0.05 || Math.abs(dy) > 0.05) continue
        const along = dx * Math.sin(t) - dy * Math.cos(t), over = dx * Math.cos(t) + dy * Math.sin(t)
        const m = Math.hypot(along / 1.7, over) / r
        if (m < 1.8) k = Math.max(k, o * (1 - smooth(0.2, 1.8, m)))
      }
      const away = 1 - smooth(0.86, 0.99, Math.max(Math.abs(x), Math.abs(y)))
      const c = 0.9 + 0.1 * body(x * 3 + 5, y * 3 + 5, 3)
      return [c, c, c, k * away]
    })
  }

  // A breath of the spray itself: fine water torn along the way it's blown, thick in the middle and gone long
  // before the picture's edge, so a run of them is one feathery plume with no puff to be seen in it.
  const wetmist = () => {
    const torn = fbmOf(noise2(2260))
    return pixels(256, (x, y) => {
      const d = Math.hypot(x + 0.25 * (torn(x * 1.5 + 8, y * 1.5 + 8, 3) - 0.5), y + 0.35 * (torn(x * 1.5 + 30, y * 1.5 + 3, 3) - 0.5))
      const body = Math.exp(-((d / 0.46) ** 2)) * (1 - smooth(0.72, 0.97, Math.max(Math.abs(x), Math.abs(y))))
      const wisp = 0.62 + 0.5 * smooth(0.2, 0.8, torn(x * 1.1 + 12, y * 1.8 + 12, 2))
      return [1, 1, 1, Math.min(1, body * 0.8 * wisp)]
    })
  }

  // Drops running over glass: x is the way they run (it tiles), y across. Each is a bead with a thread of
  // water thinning out behind it that wanders a little; small ones sit between, hardly moving the light.
  const rainglass = () => {
    const wander = tileFbm(2300, 3, 6, 3)
    s = 907
    const runs = [], beads = []
    for (let i = 0; i < 15; i++) runs.push({ x: rnd(), y: ((i + 0.2 + 0.6 * rnd()) / 15) * 1.84 - 0.92, r: 0.013 + 0.012 * rnd(), long: 0.16 + 0.34 * rnd(), a: 0.5 + 0.45 * rnd(), sway: 0.02 + 0.03 * rnd() })
    for (let i = 0; i < 80; i++) beads.push({ x: rnd(), y: (rnd() * 2 - 1) * 0.92, r: 0.005 + 0.009 * rnd() * rnd(), a: 0.3 + 0.4 * rnd() })
    const wrap = (t) => t - Math.round(t)
    // (In the picture a bead is as long as it's wide on a pane about as tall as a strip is wide.)
    const bead = (dx, dy, r) => 1 - smooth(0.5, 1.15, Math.hypot(dx * 2, dy) / r)
    return downBeam(512, (x, y) => {
      const u = (x + 1) / 2
      let a = 0, lit = 0.8
      for (const p of runs) {
        const dx = wrap(u - p.x), back = dx <= 0 ? -dx : 1 - dx
        const dy = y - p.y - p.sway * (wander(u, (p.y + 1) / 2) - wander(p.x, (p.y + 1) / 2)) * 4
        if (Math.abs(dy) > 0.07) continue
        const b = bead(dx * 0.8, dy, p.r * 1.25)
        if (b * p.a > a) { a = b * p.a; lit = 0.72 + 0.28 * smooth(-1, 1, dx / p.r) }
        if (back < p.long) {
          const t = back / p.long, w = p.r * (0.75 - 0.5 * t), k = (1 - smooth(0.25, 1.1, Math.abs(dy) / w)) * (1 - t) ** 1.2 * p.a * 0.6
          if (k > a) { a = k; lit = 0.9 }
        }
      }
      for (const p of beads) {
        const dx = wrap(u - p.x), dy = y - p.y
        if (Math.abs(dy) > 0.03 || Math.abs(dx) > 0.03) continue
        const b = bead(dx, dy, p.r) * p.a
        if (b > a) { a = b; lit = 0.72 + 0.28 * smooth(-1, 1, dx / p.r) }
      }
      return [lit, lit, lit, a * (1 - smooth(0.86, 0.98, Math.abs(y)))]
    })
  }
  return { puddle: puddle(2100), puddletwo: puddle(2150), watersheet, wetmist, rainglass }
}
