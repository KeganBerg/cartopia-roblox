// Flowing lava (client/LavaFlow): the melt, the crust broken into plates on top of it, the two together for
// phones and narrow channels, the crater lake's skin, and a soft shade for where a wall meets a floor. The
// stream pictures go down a Beam (their top where the lava comes from) and repeat end to end; their sides
// cool to a dark bank, as a real flow's do.

const mod = (a, m) => ((a % m) + m) % m
const h2 = (i, j, s) => { const v = Math.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453; return v - Math.floor(v) }

export function lava({ pixels, tileFbm, smooth }) {
  const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * Math.min(1, Math.max(0, t)))
  const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16) / 255)
  const [DEEP, RED, ORANGE, GOLD, WHITE] = ['#7d1403', '#d93206', '#ff6a12', '#ffae34', '#ffe08a'].map(hex)
  const [COLD, PLATE, WARM] = ['#1b1210', '#33221c', '#8a2408'].map(hex)
  // How far in from a crack (0 on it), and which plate, on cells nx by ny that repeat every ny down.
  const plates = (nx, ny, s, wrapX) => (x, y) => {
    const px = x * nx, py = y * ny, ci = Math.floor(px), cj = Math.floor(py)
    let a = 9, b = 9, id = 0, at = 0
    for (let i = ci - 1; i <= ci + 1; i++) for (let j = cj - 1; j <= cj + 1; j++) {
      const wi = wrapX ? mod(i, nx) : i, wj = mod(j, ny)
      const d = Math.hypot(i + 0.15 + 0.7 * h2(wi, wj, s) - px, j + 0.15 + 0.7 * h2(wi, wj, s + 9) - py)
      if (d < a) { b = a; a = d; id = h2(wi, wj, s + 20); at = (i + 0.5) / nx } else if (d < b) b = d
    }
    return [b - a, id, at]
  }
  const melt = (() => {
    const long = tileFbm(4100, 7, 2, 4), fine = tileFbm(4160, 16, 5, 4), warp = tileFbm(4220, 3, 3, 3)
    return (u, v, mid) => {
      const w = u + 0.16 * (warp(u, v) - 0.5), y = v + 0.1 * (warp(u + 0.37, v + 0.21) - 0.5)
      const t = 0.62 * long(w, y) + 0.38 * fine(w, y) - 0.1 * (1 - mid)
      const vein = Math.pow(1 - Math.min(1, Math.abs(long(w + 0.31, y + 0.4) - 0.5) * 9), 2)
      let c = mix(DEEP, RED, smooth(0.25, 0.42, t))
      c = mix(c, ORANGE, smooth(0.38, 0.54, t))
      c = mix(c, GOLD, smooth(0.52, 0.7, t) * 0.9 + 0.45 * vein * mid)
      return mix(c, WHITE, smooth(0.66, 0.85, t) * 0.7 + 0.3 * vein * vein * mid)
    }
  })()
  // The crust: [r, g, b, a]. open: how wide its cracks are (the fast middle torn open, the banks shut).
  const crust = (() => {
    const big = plates(5, 5, 3, false), small = plates(11, 12, 7, false), warp = tileFbm(4300, 4, 4, 4), skin = tileFbm(4360, 14, 12, 4)
    return (u, v, mid) => {
      // (Dragged back along the sides, where it runs slower.)
      const x = u + 0.13 * (warp(u, v) - 0.5), y = v + 0.13 * (warp(u + 0.5, v + 0.3) - 0.5) - 0.3 * (u - 0.5) * (u - 0.5)
      const [e, id, at] = big(x, y), [f] = small(x, y)
      const open = 0.05 + 0.2 * mid * (0.5 + id)
      const gone = Math.abs(at - 0.5) < 0.35 && id < 0.16 ? 1 : 0 // (a whole plate missing here and there)
      const solid = smooth(open * 0.55, open * 0.55 + 0.1, e) * (1 - gone)
      const hair = (1 - smooth(0.02, 0.1, f)) * (0.35 + 0.65 * mid)
      const g = skin(x, y)
      let c = mix(COLD, PLATE, g * 1.5 - 0.2)
      c = mix(c, WARM, 0.85 * (1 - smooth(open, open + 0.2, e)) * (0.3 + 0.7 * mid) + 0.5 * hair)
      return [...c, solid * (1 - 0.6 * hair * mid)]
    }
  })()
  const over = (top, under) => [0, 1, 2].map((i) => under[i] + (top[i] - under[i]) * top[3])
  const across = (x) => { const u = (x + 1) / 2, a = Math.abs(x); return [u, 1 - smooth(0.5, 0.98, a), 1 - smooth(0.9, 0.995, a)] }
  const lake = (() => {
    const big = plates(9, 9, 31, true), small = plates(23, 23, 37, true), warp = tileFbm(4500, 4, 4, 4), skin = tileFbm(4560, 18, 18, 4), patch = tileFbm(4620, 4, 4, 3)
    return (x, y) => {
      const u = (x + 1) / 2, v = (y + 1) / 2, r = Math.hypot(x, y)
      const wx = u + 0.12 * (warp(u, v) - 0.5), wy = v + 0.12 * (warp(u + 0.4, v + 0.6) - 0.5)
      const [e] = big(wx, wy), [f] = small(wx, wy), p = patch(u, v), g = skin(wx, wy)
      const near = smooth(0.62, 0.98, r) // (crusted over and dark round the shore)
      const cover = smooth(0.4, 0.58, p + 0.28 * r + 0.5 * near - 0.06)
      const open = 0.16 - 0.1 * near
      const solid = smooth(open * 0.4, open * 0.4 + 0.12, e) * Math.max(cover, 0.12)
      const hair = (1 - smooth(0.02, 0.1, f)) * (1 - 0.7 * near)
      const c = mix(mix(COLD, PLATE, g * 1.5 - 0.2), WARM, 0.8 * (1 - smooth(open, open + 0.25, e)) * (1 - near) + 0.45 * hair)
      return [...c, Math.max(solid * (1 - 0.5 * hair), 0.9 * smooth(0.86, 0.97, r)) * (1 - smooth(0.985, 0.998, r))]
    }
  })()
  return {
    lavamelt: () => pixels(512, (x, y) => { const [u, mid, edge] = across(x); return [...melt(u, (y + 1) / 2, mid), edge] }),
    lavaplates: () => pixels(1024, (x, y) => { const [u, mid, edge] = across(x); const c = crust(u, (y + 1) / 2, mid); return [c[0], c[1], c[2], c[3] * edge] }),
    lavastream: () => pixels(1024, (x, y) => { const [u, mid, edge] = across(x), v = (y + 1) / 2; return [...over(crust(u, v, mid), melt(u, v, mid)), edge] }),
    lavalake: () => pixels(1024, lake),
    // (Darkest down its middle, which lies along the corner, gone at both sides: no line where it ends.)
    // (A flake of ash: torn round the edge, thin in places.)
    ashflake: () => { const n = tileFbm(4700, 3, 3, 4), m = tileFbm(4720, 7, 7, 3); return pixels(128, (x, y) => { const u = (x + 1) / 2, v = (y + 1) / 2, r = Math.hypot(x * 1.15, y * 0.95) / (0.5 + 0.75 * n(u, v)), g = 0.74 + 0.26 * m(u, v); return [g, g, g, (1 - smooth(0.72, 0.98, r)) * (0.75 + 0.25 * m(v, u))] }) },
    softshade: () => pixels(64, (x) => [0, 0, 0, 0.74 * Math.pow(1 - Math.abs(x), 1.8)]),
  }
}
