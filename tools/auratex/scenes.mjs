// The moving scenes behind the biggest secrets' prize cars (client/SceneBg): each place's still
// picture, and the things that go by in it. All to the tunnel's measure (build.mjs): the scene's
// middle is the vanishing point, 1 is out to its side at a distance of 1, the ground lies BED below.
//
// A still picture is blurred along the way things rush past, so only what runs the scene's whole
// length shows (a road's edge, a wall's ledge). What goes by is one object to a picture, drawn once
// at its own size, soft at the edges.

export function scenes({ sharp, svgPng, pixels, dithered, smooth, gauss, noise2, band, mix, BED, VIEW }) {
  let s = 5
  const speck = () => ((s = (s * 16807) % 2147483647) / 2147483647 - 0.5) / 150
  const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255)
  const times = (c, v) => c.map((x) => x * v)
  // A tall or wide object, w by h pixels.
  const object = (svg, w, h) => sharp(Buffer.from(svg), { density: 72 }).resize(w, h, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer()
  // A still picture from the ray through each point: gx, gz where it meets the ground (y > 0), wz,
  // wy where it meets walls `side` out (whichever is nearer), or the open sky.
  const still = (f) => pixels(1024, (x0, y0) => {
    const x = x0 * VIEW, y = y0 * VIEW
    return [...f(x, y, Math.max(1e-4, Math.hypot(x, y))).map((v) => v + speck()), 1]
  })
  // Streaks that run away down the scene: noise across (u), the same all the way along.
  // (near: 1 up close; towards 0 the finer ones melt together, or the far ground would sparkle.)
  const streaks = (off) => {
    const n = noise2(off)
    return (u, near = 1) => 0.5 + (n(u * 9 + 30, 3) * 0.5 + n(u * 27 + 30, 9) * 0.3 + n(u * 71 + 30, 15) * 0.2 - 0.5) * near
  }

  // ── The Inferno Gate ─────────────────────────────────────────────────────────────────────────
  const infernoLava = () => {
    const rock = streaks(51), crust = streaks(57)
    return still((x, y, d) => {
      const far = smooth(0, 0.5, d)
      if (y <= 0) {
        // The cavern: black rock, lit from below, a red haze at the far end.
        const a = Math.atan2(-y, Math.abs(x)) / (Math.PI / 2)
        const lit = Math.exp(-a * 3.2)
        const c = mix(rgb('#1a0806'), rgb('#7a2310'), lit * (0.55 + 0.7 * rock(a * 6, smooth(0.05, 0.4, d))))
        return mix(rgb('#a8300e'), c, smooth(0, 0.75, d))
      }
      const u = Math.abs((x / y) * BED)
      // The lava, dark crusts drawn out along it, brightest by the stone.
      const k = crust(u * 1.4, smooth(0.01, 0.3, y))
      let lava = mix(rgb('#ff6a12'), rgb('#7d1406'), smooth(0.4, 0.68, k))
      lava = mix(lava, rgb('#ffc23d'), smooth(0.5, 0.3, k) * 0.8 + 0.35 * gauss(u - 0.46, 0.07))
      lava = times(lava, 0.72 + 0.28 * gauss(u - 0.6, 0.9))
      // The causeway: dark slabs, their edges catching the glow.
      const stone = mix(times(rgb('#3a221b'), 0.6 + 0.7 * rock(u * 2)), rgb('#ff7a2a'), gauss(u - 0.42, 0.025) * 0.75)
      const c = mix(stone, lava, smooth(0.42, 0.45, u))
      return mix(rgb('#ff7a22'), c, 0.25 + 0.75 * far)
    })
  }
  // The great skull gate, its mouth the way out: horns, brow, sockets and teeth, lit from below.
  // (Each head is drawn 100 to the measure's 1, then put where it stands: wide times as wide, down
  // that much, in a picture that goes as far out as the walls' does.)
  const front = (wide, down, g) => `<g transform="translate(0 ${down}) scale(${wide} 1)">${g}</g>`
  const box = (r) => `width="1024" height="1024" viewBox="${-r} ${-r} ${r * 2} ${r * 2}"`
  const gateSvg = (inner, r = 100) => `<svg xmlns="http://www.w3.org/2000/svg" ${box(r)}>
<defs><linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2c1210"/><stop offset=".5" stop-color="#4d1d16"/><stop offset="1" stop-color="#a53d18"/></linearGradient>
<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d9a06a"/><stop offset="1" stop-color="#5a2618"/></linearGradient>
<radialGradient id="e"><stop offset="0" stop-color="#fff3b0"/><stop offset=".35" stop-color="#ffb52e"/><stop offset="1" stop-color="#ff4a10" stop-opacity="0"/></radialGradient>
<filter id="b"><feGaussianBlur stdDeviation="1.1"/></filter><filter id="B"><feGaussianBlur stdDeviation="3"/></filter></defs>${inner}</svg>`
  const mirror = (g) => `${g}<g transform="scale(-1 1)">${g}</g>`
  const infernoGate = () => svgPng(gateSvg(front(1.35, 5, `
${mirror('<path d="M46 -34 C66 -38 84 -52 90 -82 C98 -52 90 -22 58 -12 Z" fill="url(#h)" stroke="#2a0f0a" stroke-width="1.5"/><path d="M60 -30 Q66 -26 66 -18 M70 -37 Q77 -32 77 -24 M79 -48 Q86 -43 87 -36" fill="none" stroke="#3a1510" stroke-width="1.6" opacity=".7"/>')}
<path fill-rule="evenodd" d="M-62 74 L-66 10 C-72 -30 -44 -54 0 -54 C44 -54 72 -30 66 10 L62 74 L48 74 L46 22 C40 2 22 -4 0 -4 C-22 -4 -40 2 -46 22 L-48 74 Z" fill="url(#r)" stroke="#2a0f0a" stroke-width="2" stroke-linejoin="round"/>
${mirror('<path d="M12 -26 C20 -38 46 -40 54 -24 C52 -10 24 -8 14 -16 Z" fill="#160504"/><path d="M8 -30 C20 -46 48 -48 60 -28 L55 -25 C46 -39 22 -39 11 -25 Z" fill="#8a4028" stroke="#2a0f0a" stroke-width="1"/><path d="M58 -6 Q66 6 60 26 L54 16 Q58 4 52 -4 Z" fill="#8a4028" opacity=".7"/><path d="M52 40 L64 38 M51 56 L63 55" stroke="#2a0f0a" stroke-width="1.6"/>')}
<path d="M0 -20 L7 -9 L0 -12 L-7 -9 Z" fill="#160504"/>
${mirror('<path d="M2 -4 L12 -3 L8 9 Z M14 -3 L25 0 L20 13 Z M27 1 L38 8 L31 21 Z" fill="#e8c08a" stroke="#4a1f14" stroke-width="1"/>')}
<path d="M-64 14 L-60 74 M64 14 L60 74" stroke="#ff8a3a" stroke-width="1.6" opacity=".8" filter="url(#b)"/>`), VIEW * 100), 1024)
  const infernoEyes = () => svgPng(gateSvg(mirror('<ellipse cx="35" cy="-23" rx="26" ry="19" fill="url(#e)" opacity=".75"/><ellipse cx="35" cy="-23" rx="9" ry="6.5" fill="#fff0a0" filter="url(#b)"/>')), 1024)
  const torchPost = () => object(`<svg xmlns="http://www.w3.org/2000/svg" width="170" height="512" viewBox="0 0 170 512">
<defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#160a08"/><stop offset=".45" stop-color="#6b3a28"/><stop offset="1" stop-color="#120706"/></linearGradient></defs>
<path d="M70 120 L100 120 L104 470 L66 470 Z" fill="url(#p)"/><path d="M50 470 L120 470 L130 506 L40 506 Z" fill="url(#p)"/><path d="M22 58 L148 58 L122 122 L48 122 Z" fill="url(#p)" stroke="#a8542a" stroke-width="3"/>
<rect x="60" y="226" width="50" height="14" rx="5" fill="#7a4228"/><rect x="60" y="370" width="50" height="14" rx="5" fill="#7a4228"/><path d="M30 60 L18 24 L44 58 Z M140 60 L152 24 L126 58 Z" fill="#4a251a"/></svg>`, 170, 512)

  // ── The Temple of the Stone Serpent ──────────────────────────────────────────────────────────
  const serpentHall = () => {
    const rock = streaks(61), floor = streaks(67)
    return still((x, y, d) => {
      const u = y > 0 ? Math.abs((x / y) * BED) : 9
      const far = 0.1 + 0.9 * smooth(0.02, 0.7, d)
      if (u < 0.95) {
        // Worn slabs, a carved gold line down each side, moss by the walls.
        let c = times(rgb('#4d5c4c'), 0.55 + 0.75 * floor(u * 2))
        c = mix(c, rgb('#d9b04a'), band(0.6, 0.63, 0.006, u) * 0.85)
        c = mix(c, rgb('#d9b04a'), band(0.67, 0.68, 0.005, u) * 0.6)
        c = mix(c, rgb('#3f7a3a'), smooth(0.74, 0.95, u) * 0.75)
        return times(c, far)
      }
      // The wall 0.95 out: h is how high up it (0 level with the middle, below is less).
      const h = (-y / Math.max(1e-4, Math.abs(x))) * 0.95
      let c = times(mix(rgb('#5b6b54'), rgb('#3c4a42'), smooth(-0.2, 0.9, h)), 0.5 + 0.8 * rock(h * 1.6 + 4))
      c = mix(c, rgb('#3f7a3a'), (1 - smooth(-0.5, -0.24, h)) * 0.7)
      c = mix(c, rgb('#2a372f'), band(0.06, 0.34, 0.012, h) * 0.6)
      for (const [a, b] of [[0.04, 0.065], [0.335, 0.36]]) c = mix(c, rgb('#d9b04a'), band(a, b, 0.006, h) * 0.9)
      return times(c, far)
    })
  }
  const HEAD = (inner, r = 100) => `<svg xmlns="http://www.w3.org/2000/svg" ${box(r)}>
<defs><radialGradient id="k" cy=".35"><stop offset="0" stop-color="#4f8a63"/><stop offset=".7" stop-color="#2b5a43"/><stop offset="1" stop-color="#17352a"/></radialGradient>
<radialGradient id="e"><stop offset="0" stop-color="#f2ffd0"/><stop offset=".4" stop-color="#7dff8a"/><stop offset="1" stop-color="#1bd97a" stop-opacity="0"/></radialGradient>
<filter id="b"><feGaussianBlur stdDeviation="1"/></filter></defs>${inner}</svg>`
  const serpentHead = () => {
    let scales = ''
    for (let r = 0; r < 6; r++) for (let i = 0; i <= 6; i++) {
      const px = 6 + i * 10 + (r % 2) * 5, py = -52 + r * 9 + px * px * 0.004
      if (px < 60 - r * 2) scales += `<path d="M${px - 5} ${py} Q${px} ${py + 9} ${px + 5} ${py}" fill="none" stroke="#7fd19a" stroke-width="1" opacity=".4"/>`
    }
    // A hooded cobra of carved stone, the hall's end in its open mouth.
    return svgPng(HEAD(front(1.5, 8, `
<path d="M0 -72 C46 -76 92 -48 90 -4 C88 34 70 58 58 74 L46 74 C46 40 34 14 0 14 C-34 14 -46 40 -46 74 L-58 74 C-70 58 -88 34 -90 -4 C-92 -48 -46 -76 0 -72 Z" fill="url(#k)" stroke="#0e241b" stroke-width="2"/>
${mirror(`${scales}<path d="M74 -34 Q86 -6 66 38 M66 -40 Q78 -8 58 34" fill="none" stroke="#d9b04a" stroke-width="2" opacity=".85"/>
<path d="M8 -26 C20 -42 48 -42 58 -24 C50 -6 22 -8 10 -18 Z" fill="#071410"/><path d="M4 -30 C18 -52 50 -52 64 -28 L58 -23 C46 -41 22 -41 8 -24 Z" fill="#62a878" stroke="#0e241b" stroke-width="1"/>
<path d="M14 14 C18 14 24 17 27 21 L20 46 Z" fill="#fff2cf" stroke="#4a5a3a" stroke-width="1"/>`)}
<path d="M-26 -56 Q0 -66 26 -56 L0 -40 Z" fill="#d9b04a" stroke="#5a4313" stroke-width="1.2"/><path d="M-7 -55 L0 -60 L7 -55 L0 -48 Z" fill="#34e38a"/>
${mirror('<ellipse cx="6" cy="0" rx="2.4" ry="4" fill="#071410" transform="rotate(18 6 0)"/>')}`), VIEW * 100), 1024)
  }
  const serpentEyes = () => svgPng(HEAD(mirror('<ellipse cx="35" cy="-23" rx="29" ry="21" fill="url(#e)" opacity=".7"/><ellipse cx="35" cy="-23" rx="16" ry="10" fill="#c8ff9a" filter="url(#b)"/><ellipse cx="35" cy="-23" rx="3" ry="10" fill="#06130c"/>')), 1024)
  const serpentColumn = () => {
    let coil = ''
    for (let i = 0; i < 6; i++) {
      const y = 92 + i * 62
      coil += `<path d="M38 ${y + 40} C38 ${y + 14} 118 ${y + 18} 118 ${y - 8} L118 ${y + 18} C118 ${y + 44} 38 ${y + 40} 38 ${y + 66} Z" fill="url(#g)" stroke="#1d3a2a" stroke-width="2"/>`
    }
    return object(`<svg xmlns="http://www.w3.org/2000/svg" width="156" height="512" viewBox="0 0 156 512">
<defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#26322a"/><stop offset=".4" stop-color="#8d9a80"/><stop offset="1" stop-color="#1f2a24"/></linearGradient><linearGradient id="g" x1="0" x2="1"><stop offset="0" stop-color="#1d5a3c"/><stop offset=".4" stop-color="#4fc387"/><stop offset="1" stop-color="#174a32"/></linearGradient></defs>
<rect x="36" y="40" width="84" height="430" fill="url(#p)"/>${coil}
<path d="M10 4 L146 4 L140 34 L122 56 L34 56 L16 34 Z" fill="url(#p)"/><rect x="26" y="58" width="104" height="11" rx="4" fill="#d9b04a"/><path d="M30 462 L126 462 L148 508 L8 508 Z" fill="url(#p)"/><rect x="26" y="450" width="104" height="11" rx="4" fill="#d9b04a"/><path d="M14 500 Q30 476 46 494 Q60 478 78 498 L78 508 L10 508 Z" fill="#4f8f45"/></svg>`, 156, 512)
  }

  // ── Route 55, Velora 1955 ────────────────────────────────────────────────────────────────────
  const routeCanyon = () => {
    const rock = streaks(71), sand = streaks(77), tar = streaks(83)
    return still((x, y, d) => {
      const u = y > 0 ? Math.abs((x / y) * BED) : 9
      const dusk = rgb('#ff9a6a')
      if (u < 1.02) {
        let c
        const edge = band(0.45, 0.475, 0.006, u)
        if (u < 0.52) c = mix(times(rgb('#4b4150'), 0.7 + 0.5 * tar(u * 2)), rgb('#fff1da'), edge * 0.95)
        else c = times(mix(rgb('#a9805c'), rgb('#7d6a4a'), smooth(0.7, 1, u)), 0.62 + 0.65 * sand(u * 1.5, smooth(0.01, 0.2, y)))
        if (u >= 0.5 && u < 0.54) c = mix(c, rgb('#6d5747'), 0.6)
        return mix(dusk, c, 0.2 + 0.8 * smooth(0, 0.5, d))
      }
      // The canyon's sides, 1.02 out, 0.46 above the middle; past them the evening sky.
      const h = (-y / Math.max(1e-4, Math.abs(x))) * 1.02
      const up = Math.min(1, -y / 0.5)
      const sky = mix(mix(rgb('#ffb27a'), rgb('#d0609a'), smooth(0.02, 0.42, up)), rgb('#3f2a78'), smooth(0.35, 1, up))
      let c = times(mix(rgb('#a35c48'), rgb('#7a4450'), smooth(-0.3, 0.45, h)), 0.5 + 0.85 * rock(h * 2 + 3))
      c = mix(c, rgb('#ffb98a'), band(0.4, 0.47, 0.03, h) * 0.45)
      c = mix(c, rgb('#5a3440'), band(-0.02, 0.05, 0.02, h) * 0.45)
      c = mix(dusk, c, 0.15 + 0.85 * smooth(0, 0.6, d))
      return mix(c, sky, smooth(0.45, 0.49, h))
    })
  }
  // The ring of light at the end of Route 55: soft arms of colour turning into the middle.
  const timeRing = () => dithered(512, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x)
    const arm = 0.5 + 0.5 * Math.cos(5 * a + 7.5 * Math.sqrt(d) * 2.2)
    const hue = 0.5 + 0.5 * Math.cos(2 * a - 5 * d)
    let c = mix(rgb('#ff8ec4'), rgb('#8fd6ff'), hue)
    c = mix(c, rgb('#fff4dc'), arm * 0.75)
    const rim = gauss(d - 0.86, 0.035)
    c = mix(c, [1, 1, 1], Math.min(1, rim + gauss(d, 0.2)))
    return [...c, (1 - smooth(0.86, 0.92, d)) * (0.78 + 0.2 * arm) + rim * 0.6 * (1 - smooth(0.9, 0.98, d))]
  })
  const roadPine = () => {
    let tiers = ''
    for (let i = 0; i < 5; i++) {
      const y = 20 + i * 78, w = 46 + i * 24
      tiers = `<path d="M160 ${y} C${160 + w * 0.5} ${y + 60} ${160 + w * 0.8} ${y + 96} ${160 + w} ${y + 118} Q${160 + w * 0.5} ${y + 112} 160 ${y + 132} Q${160 - w * 0.5} ${y + 112} ${160 - w} ${y + 118} C${160 - w * 0.8} ${y + 96} ${160 - w * 0.5} ${y + 60} 160 ${y} Z" fill="url(#g)" stroke="#173428" stroke-width="2"/>` + tiers
    }
    return object(`<svg xmlns="http://www.w3.org/2000/svg" width="320" height="512" viewBox="0 0 320 512"><defs><linearGradient id="g" x1="0" x2="1"><stop offset="0" stop-color="#1f4a3a"/><stop offset=".5" stop-color="#3f7f5a"/><stop offset="1" stop-color="#1f4a3a"/></linearGradient></defs><rect x="146" y="420" width="28" height="88" rx="6" fill="#5a3a2c"/>${tiers}</svg>`, 320, 512)
  }
  const roadPole = () => object(`<svg xmlns="http://www.w3.org/2000/svg" width="210" height="512" viewBox="0 0 210 512"><defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#3c2a26"/><stop offset=".45" stop-color="#8a6450"/><stop offset="1" stop-color="#33221f"/></linearGradient></defs>
<path d="M97 10 L113 10 L117 508 L93 508 Z" fill="url(#p)"/><rect x="18" y="42" width="174" height="13" rx="4" fill="url(#p)"/><rect x="40" y="84" width="130" height="12" rx="4" fill="url(#p)"/><path d="M74 55 L104 100 M136 55 L106 100" stroke="#4a332c" stroke-width="5"/>
${[26, 62, 148, 184].map((x) => `<rect x="${x - 5}" y="26" width="10" height="17" rx="4" fill="#bfe6dd"/>`).join('')}${[48, 162].map((x) => `<rect x="${x - 5}" y="69" width="10" height="16" rx="4" fill="#bfe6dd"/>`).join('')}</svg>`, 210, 512)

  // ── The Sky Climb ────────────────────────────────────────────────────────────────────────────
  const skyAbove = () => {
    const veil = streaks(91)
    return still((x, y, d) => {
      if (y <= 0) {
        const up = Math.min(1, -y / 0.52)
        const c = mix(mix(mix(rgb('#fff6e0'), rgb('#dff3ff'), smooth(0, 0.2, up)), rgb('#69b8f5'), smooth(0.05, 0.5, up)), rgb('#2c62c9'), smooth(0.35, 1, up))
        return mix(rgb('#fff3cf'), c, smooth(0, 0.4, d))
      }
      // The cloud tops below, blue in their hollows, going away to the bright horizon.
      const u = Math.abs((x / y) * BED)
      const c = mix(rgb('#f7fbff'), rgb('#7fb2e6'), smooth(0.34, 0.68, veil(u * 1.1, smooth(0.01, 0.3, y))) * 0.85)
      return mix(rgb('#fff6e0'), c, smooth(0, 0.55, y))
    })
  }
  // One heaped cloud: many round heads, lit from above, blue underneath, soft all round.
  const skyCloud = () => {
    const n = noise2(97)
    const heads = [[0, -0.12, 0.42], [-0.36, 0.04, 0.32], [0.36, 0.02, 0.33], [-0.62, 0.17, 0.2], [0.63, 0.16, 0.2], [-0.17, -0.3, 0.26], [0.2, -0.27, 0.27], [0, 0.16, 0.4]]
    return dithered(512, (x, y) => {
      const wx = x + 0.1 * (n(x * 5 + 9, y * 5 + 9) - 0.5) + 0.05 * (n(x * 13 + 3, y * 13 + 3) - 0.5)
      const wy = y + 0.1 * (n(x * 5 + 29, y * 5 + 19) - 0.5) + 0.05 * (n(x * 13 + 23, y * 13 + 13) - 0.5)
      let a = 0, lit = 0, sum = 0
      for (const [cx, cy, r] of heads) {
        const dx = (wx - cx) / r, dy = (wy - cy) / r, q = dx * dx + dy * dy
        const inside = 1 - smooth(0.72, 1.12, Math.sqrt(q))
        a = Math.max(a, inside)
        const w = inside * Math.exp(-2.2 * q)
        lit += w * (0.62 - 0.5 * dy)
        sum += w
      }
      const l = Math.min(1, Math.max(0, sum > 1e-5 ? lit / sum : 0.4) + 0.08 - 0.45 * smooth(-0.05, 0.45, y))
      const c = mix(rgb('#8fb4de'), [1, 1, 1], smooth(0.05, 0.62, l))
      return [...c, a * (1 - smooth(0.24, 0.5, y + 0.06 * n(x * 6, 3))) * (1 - smooth(0.82, 0.98, Math.abs(x)))]
    })
  }

  // ── Halloran's Lab ───────────────────────────────────────────────────────────────────────────
  const labHall = () => {
    const rock = streaks(101), slab = streaks(107)
    return still((x, y, d) => {
      const u = y > 0 ? Math.abs((x / y) * BED) : 9
      const haze = rgb('#6d4fc0')
      let c
      if (u < 1) {
        // Concrete, a track lit at both edges.
        c = times(rgb('#8f93a6'), 0.6 + 0.5 * slab(u * 1.2))
        if (u < 0.5) c = mix(c, rgb('#1b2238'), 0.72)
        c = mix(c, rgb('#6fe6ff'), band(0.485, 0.505, 0.005, u) + 0.4 * gauss(u - 0.495, 0.045))
      } else {
        const h = (-y / Math.max(1e-4, Math.abs(x)))
        c = times(mix(rgb('#5f6684'), rgb('#343a56'), smooth(-0.3, 0.7, h)), 0.45 + 0.95 * rock(h * 1.7 + 2))
        c = mix(c, rgb('#b48aff'), 0.22 * gauss(h - 0.05, 0.35))
      }
      return mix(haze, c, 0.12 + 0.88 * smooth(0, 0.62, d))
    })
  }
  const ring = (inner) => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-100 -100 200 200"><defs><filter id="b" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter><radialGradient id="c"><stop offset="0" stop-color="#ffffff"/><stop offset=".4" stop-color="#d9c2ff"/><stop offset="1" stop-color="#8b55f0" stop-opacity="0"/></radialGradient></defs>${inner}</svg>`, 1024)
  const around = (n, f) => Array.from({ length: n }, (_, i) => `<g transform="rotate(${(360 / n) * i})">${f(i)}</g>`).join('')
  const labCore = () => ring(`<circle r="84" fill="none" stroke="#a970ff" stroke-width="7" opacity=".55" filter="url(#b)"/><circle r="84" fill="none" stroke="#e6d6ff" stroke-width="3.4"/><circle r="72" fill="none" stroke="#7c4fd6" stroke-width="7"/>
${around(20, () => '<rect x="-1.3" y="-77" width="2.6" height="10" rx="1.2" fill="#d9c2ff"/>')}${around(5, (i) => `<circle cy="-84" r="7.5" fill="${['#ff7a9c', '#ffd23d', '#6fe6ff', '#7dffb0', '#c08bff'][i]}" stroke="#ffffff" stroke-width="2"/>`)}<circle r="46" fill="url(#c)" opacity=".7"/>`)
  const labRing = () => ring(`<circle r="54" fill="none" stroke="#6fe6ff" stroke-width="7" opacity=".45" filter="url(#b)"/>${around(3, () => '<path d="M0 -54 A54 54 0 0 1 46.8 -27" fill="none" stroke="#c9f6ff" stroke-width="4" stroke-linecap="round"/>')}${around(6, () => '<path d="M0 -36 A36 36 0 0 1 18 -31.2" fill="none" stroke="#c9a6ff" stroke-width="3.4" stroke-linecap="round"/>')}`)
  // A concrete frame across the hall: two legs and a beam, a light down each leg, joints cast in.
  const labFrame = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-100 -100 200 200"><defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#5a6078"/><stop offset=".45" stop-color="#b9bdcc"/><stop offset="1" stop-color="#80869c"/></linearGradient><linearGradient id="t" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#4c5268"/><stop offset="1" stop-color="#9da2b6"/></linearGradient><filter id="b" x="-300%" y="-20%" width="700%" height="140%"><feGaussianBlur stdDeviation="3.4"/></filter></defs>
${mirror('<path d="M74 -62 L92 -62 L92 50 L74 50 Z" fill="url(#p)"/><path d="M74 -30 L92 -30 M74 14 L92 14" stroke="#565c74" stroke-width="1"/><path d="M71 40 L95 40 L97 50 L69 50 Z" fill="url(#p)"/><rect x="80" y="-22" width="6" height="48" rx="3" fill="#bff4ff" opacity=".8" filter="url(#b)"/><rect x="81.2" y="-21" width="3.6" height="46" rx="1.8" fill="#f4feff"/>')}
<path d="M-92 -78 L92 -78 L92 -60 L74 -60 L68 -54 L-68 -54 L-74 -60 L-92 -60 Z" fill="url(#t)"/><path d="M-68 -53 L68 -53" stroke="#6fe6ff" stroke-width="1.6"/></svg>`, 1024)
  const labCrate = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-50 -50 100 100">
<path d="M-34 -14 L4 -28 L36 -14 L-2 2 Z" fill="#e9a35c"/><path d="M-34 -14 L-2 2 L-2 38 L-34 20 Z" fill="#c1702f"/><path d="M36 -14 L-2 2 L-2 38 L36 20 Z" fill="#96501f"/>
<path d="M-34 -8 L-2 8 L36 -8 M-34 13 L-2 31 L36 13" fill="none" stroke="#3a2a30" stroke-width="4"/><path d="M-34 -14 L4 -28 L36 -14 L36 20 L-2 38 L-34 20 Z" fill="none" stroke="#5a3018" stroke-width="2" stroke-linejoin="round"/></svg>`, 256)

  // ── Canary Deep ──────────────────────────────────────────────────────────────────────────────
  // The old mine's drift: slate walls with a violet and a copper vein running down them, gravel
  // and rails underfoot, lamplight at the far end.
  const mineDrift = () => {
    const rock = streaks(121), grit = streaks(127), sway = noise2(131)
    return still((x, y, d) => {
      const near = smooth(0.05, 0.4, d)
      const u = y > 0 ? Math.abs((x / y) * BED) : 9
      const haze = rgb('#d08a3c')
      let c
      if (u < 0.92) {
        c = times(rgb('#6b5a4e'), 0.55 + 0.6 * grit(u * 1.6, near))
        c = mix(c, rgb('#2b221d'), 0.5 * smooth(0.6, 0.92, u))
        c = mix(c, rgb('#ffe2b0'), 0.85 * band(0.352, 0.378, 0.006, u))
      } else {
        const side = x < 0 ? 0 : 7
        const h = -y / Math.max(1e-4, Math.abs(x))
        const a = Math.atan(h)
        c = times(mix(rgb('#6a5a68'), rgb('#2c2838'), smooth(-0.4, 1, a)), 0.4 + 0.95 * rock(a * 2.1 + side, near))
        // The vein: a broad seam of ore, brighter and duller in patches, never one clean line.
        const along = Math.log(d + 0.02)
        const seam = 0.24 + (sway(a * 3 + side, along * 2.2) - 0.5) * 0.3
        const rich = smooth(0.3, 0.75, sway(along * 5 + side, a * 9 + 40))
        const ore = Math.exp(-(((a - seam) / (0.05 + 0.07 * rich)) ** 2)) * (0.35 + 0.65 * rock(a * 9 + 3 + side, near))
        c = mix(c, rgb(side ? '#d9854d' : '#8f63d6'), 0.8 * ore)
        c = mix(c, rgb(side ? '#ffd0a0' : '#dcc4ff'), 0.45 * ore * ore * rich)
      }
      return mix(haze, c, 0.1 + 0.9 * smooth(0, 0.7, d))
    })
  }
  // A timber set: two squared posts leaning in, a cap beam, wedges and iron dogs, a lantern hook.
  const mineTimber = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-100 -100 200 200"><defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#5b3a22"/><stop offset=".4" stop-color="#b98250"/><stop offset="1" stop-color="#6d4729"/></linearGradient><linearGradient id="t" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#5a3a23"/><stop offset=".6" stop-color="#a8733f"/><stop offset="1" stop-color="#c98f57"/></linearGradient></defs>
${mirror('<path d="M66 -58 L81 -58 L92 50 L75 50 Z" fill="url(#p)"/><path d="M70 -50 C72 -20 77 10 79 48 M75 -52 C79 -14 82 8 86 47" stroke="#53341e" stroke-width="1" fill="none" opacity=".65"/><path d="M72 42 L95 42 L97 51 L70 51 Z" fill="#74706e"/><path d="M52 -58 L66 -58 L70 -38 Z" fill="#8a5b35"/><rect x="63" y="-61" width="21" height="5" rx="2" fill="#3c3a40"/><circle cx="67" cy="-58.5" r="1.5" fill="#a9a6ac"/><circle cx="80" cy="-58.5" r="1.5" fill="#a9a6ac"/>')}
<path d="M-93 -76 L93 -78 L94 -59 L-94 -58 Z" fill="url(#t)"/><path d="M-90 -71 C-40 -69 20 -74 91 -72 M-90 -65 C-30 -67 40 -63 91 -65" stroke="#53341e" stroke-width="1" fill="none" opacity=".6"/><ellipse cx="-34" cy="-68" rx="4" ry="2" fill="#53341e" opacity=".6"/><ellipse cx="47" cy="-68" rx="3.4" ry="1.8" fill="#53341e" opacity=".6"/></svg>`, 1024)
  // A brass miner's lantern on its hook.
  const mineLamp = () => object(`<svg xmlns="http://www.w3.org/2000/svg" width="256" height="384" viewBox="0 0 256 384"><defs><linearGradient id="b" x1="0" x2="1"><stop offset="0" stop-color="#7a4e1e"/><stop offset=".4" stop-color="#ffd98c"/><stop offset="1" stop-color="#8a5a24"/></linearGradient><radialGradient id="g"><stop offset="0" stop-color="#fffbe6"/><stop offset=".5" stop-color="#ffd36b"/><stop offset="1" stop-color="#f09a2e"/></radialGradient></defs>
<path d="M128 14 C176 14 190 60 186 112 M128 14 C80 14 66 60 70 112" fill="none" stroke="#8a5a24" stroke-width="9" stroke-linecap="round"/><path d="M92 108 Q128 62 164 108 Z" fill="url(#b)"/><rect x="66" y="104" width="124" height="26" rx="11" fill="url(#b)"/><rect x="78" y="130" width="100" height="136" rx="16" fill="url(#g)"/><path d="M98 132 V264 M158 132 V264" stroke="#8a5a24" stroke-width="8"/><rect x="60" y="262" width="136" height="30" rx="12" fill="url(#b)"/><path d="M72 292 H184 L176 340 Q128 356 80 340 Z" fill="url(#b)"/></svg>`, 256, 384)
  // A cluster of violet gems breaking out of a heap of slate.
  const mineGems = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-100 -100 200 200">${[[-36, 28, -32, 0.72], [38, 26, 30, 0.76], [0, 14, -3, 1.05], [-16, 40, -14, 0.6], [21, 42, 16, 0.56]].map(([x, y, r, k]) => `<g transform="translate(${x} ${y}) rotate(${r}) scale(${k})"><path d="M-19 40 L-22 -38 L0 -78 L0 46 Z" fill="#d3aaff"/><path d="M0 -28 L22 -38 L19 40 L0 46 Z" fill="#7a4cc4"/><path d="M-22 -38 L0 -78 L22 -38 L0 -28 Z" fill="#f1e2ff"/><path d="M0 -78 L22 -38 L0 -28 Z" fill="#b98af2"/></g>`).join('')}
<path d="M-92 96 L-86 72 L-62 58 L-40 66 L-22 54 L4 64 L26 55 L48 66 L70 60 L88 76 L94 96 Z" fill="#4a4354"/><path d="M-86 72 L-62 58 L-40 66 L-54 82 Z M-22 54 L4 64 L-8 80 L-30 74 Z M26 55 L48 66 L36 82 L14 74 Z M70 60 L88 76 L66 84 Z" fill="#7b7088"/><path d="M-40 66 L-22 54 L-30 74 Z M4 64 L26 55 L14 74 Z M48 66 L70 60 L66 84 Z" fill="#5f566c"/></svg>`, 512)

  // ── Night at the Museum ──────────────────────────────────────────────────────────────────────
  // The great hall after dark: a red carpet with brass edges down a polished floor, plum walls over
  // dark panelling, the first sun lying along the floor.
  const galleryHall = () => {
    const wood = streaks(151), wall = streaks(157)
    return still((x, y, d) => {
      const near = smooth(0.05, 0.4, d)
      const u = y > 0 ? Math.abs((x / y) * BED) : 9
      const haze = rgb('#ffb27a')
      let c
      if (u < 0.92) {
        c = times(rgb('#6a3f38'), 0.6 + 0.6 * wood(u * 2.4, near))
        c = mix(c, rgb('#ffc48a'), 0.34 * gauss(u - 0.62, 0.16) * (1 - smooth(0.1, 0.9, d)))
        if (u < 0.36) c = times(mix(rgb('#b3243f'), rgb('#7d1430'), smooth(0, 0.36, u)), 0.86 + 0.24 * wood(u * 7 + 3, near))
        c = mix(c, rgb('#ffd98a'), 0.9 * band(0.35, 0.375, 0.006, u))
        c = mix(c, rgb('#241026'), 0.6 * smooth(0.72, 0.92, u))
      } else {
        const h = -y / Math.max(1e-4, Math.abs(x))
        c = times(mix(rgb('#6d4390'), rgb('#2f1a4c'), smooth(-0.1, 1.1, h)), 0.82 + 0.3 * wall(h * 1.3 + 2, near))
        if (h < -0.1) c = times(rgb('#5a3140'), 0.7 + 0.5 * wall(h * 4 + 9, near))
        c = mix(c, rgb('#ffd98a'), 0.8 * band(-0.115, -0.085, 0.008, h))
        c = mix(c, rgb('#ffcf9a'), 0.2 * gauss(h - 0.25, 0.3))
      }
      return mix(haze, c, 0.1 + 0.9 * smooth(0, 0.66, d))
    })
  }
  // The arch at the hall's end, the sun just up over the city outside.
  const galleryDawn = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-100 -100 200 200"><defs><linearGradient id="s" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#7d6fd0"/><stop offset=".45" stop-color="#ff9fae"/><stop offset=".8" stop-color="#ffd48a"/><stop offset="1" stop-color="#fff0c0"/></linearGradient><linearGradient id="b" x1="0" x2="1"><stop offset="0" stop-color="#a8752f"/><stop offset=".5" stop-color="#ffe2a0"/><stop offset="1" stop-color="#a8752f"/></linearGradient><radialGradient id="g"><stop offset="0" stop-color="#fffdf0"/><stop offset=".45" stop-color="#ffe9a8"/><stop offset="1" stop-color="#ffd27a" stop-opacity="0"/></radialGradient><clipPath id="c"><path d="M-62 70 V-8 A62 62 0 0 1 62 -8 V70 Z"/></clipPath></defs>
<g clip-path="url(#c)"><rect x="-70" y="-80" width="140" height="160" fill="url(#s)"/><circle cy="8" r="56" fill="url(#g)"/><circle cy="8" r="19" fill="#fffbe6"/><path d="M-70 80 V30 H-58 V12 H-49 V34 H-42 V20 H-33 V42 H-25 V33 H-17 V47 H-6 V41 H6 V48 H16 V30 H24 V40 H32 V14 H36 V6 H40 V14 H44 V36 H52 V24 H61 V34 H70 V80 Z" fill="#8f4a78"/></g>
<path d="M-66 72 V-8 A66 66 0 0 1 66 -8 V72" fill="none" stroke="url(#b)" stroke-width="8"/></svg>`, 1024)
  // An arch across the hall: two fluted columns, brass at foot and head, a coffered beam between.
  const galleryArch = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="-100 -100 200 200"><defs><linearGradient id="p" x1="0" x2="1"><stop offset="0" stop-color="#6d4a7e"/><stop offset=".42" stop-color="#e6cfe0"/><stop offset="1" stop-color="#8d68a0"/></linearGradient><linearGradient id="t" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#4d2f66"/><stop offset="1" stop-color="#b394c4"/></linearGradient><linearGradient id="b" x1="0" x2="1"><stop offset="0" stop-color="#8f5f22"/><stop offset=".42" stop-color="#ffe2a0"/><stop offset="1" stop-color="#9a6a2c"/></linearGradient></defs>
${mirror('<path d="M75 -54 L91 -54 L92 44 L74 44 Z" fill="url(#p)"/><path d="M78.5 -48 V40 M82.5 -48 V40 M86.5 -48 V40" stroke="#6a4678" stroke-width="1.3" opacity=".6" stroke-linecap="round"/><rect x="72" y="-60" width="22" height="7" rx="2.5" fill="url(#b)"/><rect x="74" y="-53" width="18" height="3" rx="1.5" fill="url(#b)"/><rect x="72" y="41" width="22" height="4" rx="2" fill="url(#b)"/><rect x="70" y="44" width="26" height="8" rx="2" fill="url(#p)"/>')}
<path d="M-94 -79 L94 -79 L94 -60 L73 -60 C62 -60 58 -66 40 -66 L-40 -66 C-58 -66 -62 -60 -73 -60 L-94 -60 Z" fill="url(#t)"/><path d="M-73 -60 C-62 -60 -58 -66 -40 -66 L40 -66 C58 -66 62 -60 73 -60" fill="none" stroke="#ffd98a" stroke-width="2.2"/></svg>`, 1024)
  // One of the exhibits head on, on its plinth: an old saloon with its eyes open.
  const galleryCar = () => svgPng(`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-100 -100 200 200"><defs><linearGradient id="h" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#7f9be0"/><stop offset="1" stop-color="#33407e"/></linearGradient><linearGradient id="r" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#5b72ba"/><stop offset="1" stop-color="#2c3568"/></linearGradient><linearGradient id="b" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#ffe9b4"/><stop offset="1" stop-color="#a8752f"/></linearGradient><linearGradient id="p" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#d9c3e2"/><stop offset="1" stop-color="#5f3f78"/></linearGradient><radialGradient id="e"><stop offset="0" stop-color="#ffffff"/><stop offset=".55" stop-color="#ffe9a0"/><stop offset="1" stop-color="#ffb43d"/></radialGradient></defs>
<ellipse cy="80" rx="92" ry="13" fill="#3a2350"/><path d="M-90 62 V78 A90 12 0 0 0 90 78 V62 Z" fill="url(#p)"/><ellipse cy="62" rx="90" ry="12" fill="#cdb4d8"/><ellipse cy="62" rx="90" ry="12" fill="none" stroke="#ffd98a" stroke-width="2"/>
<rect x="-62" y="24" width="20" height="40" rx="7" fill="#17131f"/><rect x="42" y="24" width="20" height="40" rx="7" fill="#17131f"/>
<path d="M-38 -30 C-36 -62 -24 -68 0 -68 C24 -68 36 -62 38 -30 Z" fill="url(#r)"/><path d="M-30 -32 C-29 -54 -20 -59 0 -59 C20 -59 29 -54 30 -32 Z" fill="#ffd9a0" opacity=".85"/><path d="M0 -59 V-32" stroke="#2c3568" stroke-width="3"/>
<path d="M-70 44 C-74 8 -60 -4 -44 2 L-38 -30 H38 L44 2 C60 -4 74 8 70 44 C60 30 46 32 40 50 H-40 C-46 32 -60 30 -70 44 Z" fill="url(#h)"/>
<path d="M-22 48 V-6 C-22 -20 -12 -26 0 -26 C12 -26 22 -20 22 -6 V48 Z" fill="url(#b)"/><path d="M-16 44 V-5 C-16 -15 -9 -20 0 -20 C9 -20 16 -15 16 -5 V44 Z" fill="#2a2036"/><path d="M-10 43 V-12 M-5 43 V-17 M0 43 V-19 M5 43 V-17 M10 43 V-12" stroke="#ffe2a0" stroke-width="2"/>
<rect x="-66" y="46" width="132" height="8" rx="4" fill="url(#b)"/>
<circle cx="-41" cy="8" r="17" fill="url(#b)"/><circle cx="41" cy="8" r="17" fill="url(#b)"/><circle cx="-41" cy="8" r="13" fill="url(#e)"/><circle cx="41" cy="8" r="13" fill="url(#e)"/><circle cx="-37" cy="9" r="5.5" fill="#2a1a3c"/><circle cx="37" cy="9" r="5.5" fill="#2a1a3c"/><circle cx="-35.4" cy="7" r="1.8" fill="#fff"/><circle cx="38.6" cy="7" r="1.8" fill="#fff"/></svg>`, 512)

  // A plain bar across the ground (a sleeper, a line down the road), soft at its edges so it glides:
  // white, for the scene to colour. Fills 0.94 of the width and 0.8 of the height (SceneBg's SLAT_W, _H).
  const slat = () => {
    const w = 256, h = 64, out = Buffer.alloc(w * h * 4, 255)
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const x = Math.abs((i + 0.5) / w * 2 - 1), y = Math.abs((j + 0.5) / h * 2 - 1)
      out[(j * w + i) * 4 + 3] = Math.round(255 * (1 - smooth(0.88, 1, x)) * (1 - smooth(0.62, 0.98, y)))
    }
    return sharp(out, { raw: { width: w, height: h, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  }

  return {
    slat,
    galleryhall: galleryHall, gallerydawn: galleryDawn, galleryarch: galleryArch, gallerycar: galleryCar,
    minedrift: mineDrift, minetimber: mineTimber, minelamp: mineLamp, minegems: mineGems,
    infernolava: infernoLava, infernogate: infernoGate, infernoeyes: infernoEyes, torchpost: torchPost,
    serpenthall: serpentHall, serpenthead: serpentHead, serpenteyes: serpentEyes, serpentcolumn: serpentColumn,
    routecanyon: routeCanyon, timering: timeRing, roadpine: roadPine, roadpole: roadPole,
    skyabove: skyAbove, skycloud: skyCloud,
    labhall: labHall, labcore: labCore, labring: labRing, labframe: labFrame, labcrate: labCrate,
  }
}
