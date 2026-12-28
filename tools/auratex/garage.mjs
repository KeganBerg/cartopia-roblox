// The garage the Lucky Roll's new best comes out of (client/Popups/RollShow): the wall and its
// doorway at night, one steel section of the roller door, what flies when it goes, and the room behind.
// The wall and the room are drawn to RollShow's own units: the doorway is 640 x 420, in the middle.
// The door, the dents, the scraps and the cracks are white and grey, for the show to colour.

export function garage({ sharp }) {
  let s = 97
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  const between = (a, b) => a + rnd() * (b - a)
  const f1 = (v) => v.toFixed(1)
  const grey = (v) => { const c = Math.round(Math.min(1, Math.max(0, v)) * 255); return `rgb(${c},${c},${c})` }
  const draw = (body, vw, vh, w, h) => sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${vw} ${vh}">${body}</svg>`), { density: 72 }).resize(w, h, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer()

  // The wall: 1280 x 960, the doorway from (320, 270) to (960, 690), melting into the dark all round.
  const wall = () => {
    let blocks = ''
    for (let row = 0; row < 18; row++) for (let col = -1; col < 15; col++) {
      const x = col * 96 + (row % 2) * 48, y = row * 40 - 30
      const v = between(-7, 7)
      const c = [62 + v, 70 + v, 98 + v].map(Math.round)
      blocks += `<rect x="${x + 2}" y="${y + 2}" width="92" height="36" rx="4" fill="rgb(${c})"/><path d="M${x + 5} ${y + 3.5}H${x + 91}" stroke="#fff" stroke-opacity=".09" stroke-width="2"/><path d="M${x + 5} ${y + 36.5}H${x + 91}" stroke="#000" stroke-opacity=".22" stroke-width="2"/>`
      if (rnd() < 0.3) blocks += `<path d="M${f1(x + between(10, 70))} ${f1(y + between(9, 28))}l${f1(between(5, 14))} ${f1(between(-3, 3))}" stroke="#000" stroke-opacity=".16" stroke-width="2.4" stroke-linecap="round"/>`
    }
    let floor = ''
    for (let i = -9; i <= 9; i++) floor += `<path d="M${640 + i * 92} 694L${640 + i * 190} 960" stroke="#0a0d18" stroke-opacity=".45" stroke-width="3"/>`
    for (const y of [726, 778, 862]) floor += `<path d="M0 ${y}H1280" stroke="#0a0d18" stroke-opacity=".4" stroke-width="3"/><path d="M0 ${y + 3}H1280" stroke="#fff" stroke-opacity=".06" stroke-width="2"/>`
    let rivets = ''
    for (let y = 290; y < 690; y += 44) for (const x of [304, 976]) rivets += `<circle cx="${x}" cy="${y}" r="4.6" fill="#1b2136"/><circle cx="${x - 0.8}" cy="${y - 1}" r="3.4" fill="#8f9cc0"/>`
    const lamp = (x) => `<rect x="${x - 25}" y="316" width="50" height="104" rx="13" fill="#141a2c"/><rect x="${x - 21}" y="320" width="42" height="96" rx="10" fill="#4a5678"/><rect x="${x - 15}" y="327" width="30" height="82" rx="7" fill="#0e1220"/><rect x="${x - 10}" y="302" width="20" height="16" rx="5" fill="#2a3350"/>`
    const ribs = [0, 1, 2].map((i) => `<path d="M322 ${196 + i * 28}H958" stroke="#fff" stroke-opacity="${0.1 - i * 0.03}" stroke-width="2"/>`).join('')
    return draw(`<defs>
<linearGradient id="top" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#04060e" stop-opacity=".7"/><stop offset=".5" stop-color="#04060e" stop-opacity=".12"/><stop offset="1" stop-color="#04060e" stop-opacity=".42"/></linearGradient>
<linearGradient id="floor" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#4c546c"/><stop offset="1" stop-color="#20253a"/></linearGradient>
<linearGradient id="steel" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#7a87ad"/><stop offset=".18" stop-color="#4d597c"/><stop offset="1" stop-color="#2a3350"/></linearGradient>
<linearGradient id="post" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#6b789e"/><stop offset=".5" stop-color="#46516f"/><stop offset="1" stop-color="#262e48"/></linearGradient>
<linearGradient id="board" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#222a44"/><stop offset="1" stop-color="#151b30"/></linearGradient>
<filter id="melt" filterUnits="userSpaceOnUse" x="-200" y="-200" width="1680" height="1360"><feGaussianBlur stdDeviation="46"/></filter>
<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="9"/></filter>
<mask id="m"><rect x="128" y="112" width="1024" height="736" rx="120" fill="#fff" filter="url(#melt)"/><rect x="320" y="270" width="640" height="420" fill="#000"/></mask></defs>
<g mask="url(#m)"><rect width="1280" height="960" fill="#252b42"/>${blocks}
<rect y="690" width="1280" height="270" fill="url(#floor)"/>${floor}
<rect width="1280" height="690" fill="url(#top)"/>
<rect x="276" y="170" width="728" height="526" rx="16" fill="#000" opacity=".42" filter="url(#soft)"/>
<rect x="288" y="262" width="32" height="434" rx="5" fill="url(#post)"/><rect x="960" y="262" width="32" height="434" rx="5" fill="url(#post)"/>${rivets}
<rect x="276" y="166" width="728" height="106" rx="16" fill="#11172a"/><rect x="280" y="168" width="720" height="98" rx="14" fill="url(#steel)"/><rect x="298" y="182" width="684" height="72" rx="10" fill="url(#board)"/>${ribs.replaceAll('322', '312').replaceAll('958', '968')}
<path d="M300 184H980" stroke="#000" stroke-opacity=".5" stroke-width="4"/>
${[222, 1058].map((x) => `<path d="M${x} 306V60" stroke="#0d1220" stroke-width="11"/><path d="M${x} 306V60" stroke="#56628a" stroke-width="7"/><path d="M${x - 2} 306V60" stroke="#a5b1d6" stroke-opacity=".5" stroke-width="1.6"/><rect x="${x - 10}" y="222" width="20" height="9" rx="3" fill="#2a3350"/>`).join('')}${lamp(222)}${lamp(1058)}
<g opacity=".9"><path d="M1128 0V692" stroke="#0d1220" stroke-width="27"/><path d="M1128 0V692" stroke="#3f4a6c" stroke-width="21"/><path d="M1122 0V692" stroke="#8d9ac2" stroke-opacity=".5" stroke-width="4"/>${[250, 460, 640].map((y) => `<rect x="1111" y="${y}" width="34" height="13" rx="4" fill="#2a3350"/><path d="M1113 ${y + 2}h30" stroke="#fff" stroke-opacity=".25" stroke-width="2"/>`).join('')}</g>
<g transform="translate(118 566)"><rect x="0" y="34" width="86" height="92" rx="7" fill="#0b0f1c" opacity=".5" transform="translate(5 5)"/><rect y="34" width="86" height="92" rx="7" fill="#39436a"/><path d="M0 62h86M0 96h86" stroke="#0b0f1c" stroke-opacity=".6" stroke-width="5"/><path d="M4 37h78" stroke="#a5b1d6" stroke-opacity=".6" stroke-width="3"/><ellipse cx="43" cy="35" rx="41" ry="7" fill="#1a2138"/></g>
<rect x="282" y="688" width="716" height="14" rx="4" fill="#161c30"/><path d="M288 690H992" stroke="#fff" stroke-opacity=".14" stroke-width="2"/></g>`, 1280, 960, 1024, 768)
  }

  // ── The door's sections, 640 x 84 each: its windows (the glass is clear: whatever shines behind it
  // shows), two plain ones, and the bottom one with its handle, lock and rubber lip. Light from above.
  const DOOR_DEFS = `<linearGradient id="face" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="${grey(0.98)}"/><stop offset=".05" stop-color="${grey(0.84)}"/><stop offset=".5" stop-color="${grey(0.76)}"/><stop offset=".9" stop-color="${grey(0.64)}"/><stop offset=".955" stop-color="${grey(0.36)}"/><stop offset="1" stop-color="${grey(0.16)}"/></linearGradient>
<linearGradient id="in" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="${grey(0.56)}"/><stop offset=".2" stop-color="${grey(0.68)}"/><stop offset="1" stop-color="${grey(0.8)}"/></linearGradient>
<linearGradient id="raise" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="${grey(0.94)}"/><stop offset=".14" stop-color="${grey(0.82)}"/><stop offset="1" stop-color="${grey(0.68)}"/></linearGradient>
<linearGradient id="glass" x1="0" x2="1" y1="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset=".3" stop-color="#fff" stop-opacity=".1"/><stop offset=".31" stop-color="#fff" stop-opacity=".26"/><stop offset=".46" stop-color="#fff" stop-opacity=".22"/><stop offset=".47" stop-color="#fff" stop-opacity=".04"/><stop offset="1" stop-color="#000" stop-opacity=".22"/></linearGradient>
<linearGradient id="chrome" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".45" stop-color="${grey(0.74)}"/><stop offset=".55" stop-color="${grey(0.42)}"/><stop offset="1" stop-color="${grey(0.8)}"/></linearGradient>`
  const section = (kind) => {
    const xs = [22, 173, 324, 475], w = 143
    const windows = kind === 0
    const out = []
    // The sheet, with the windows cut out of it.
    const holes = windows ? xs.map((x) => `M${x + 13} 22h${w - 26}a6 6 0 0 1 6 6v26a6 6 0 0 1 -6 6h${-(w - 26)}a6 6 0 0 1 -6 -6v-26a6 6 0 0 1 6 -6Z`).join('') : ''
    out.push(`<path fill-rule="evenodd" d="M3 0H637a3 3 0 0 1 3 3V84H0V3a3 3 0 0 1 3 -3Z${holes}" fill="url(#face)"/>`)
    // Rolled grain along the steel.
    for (let i = 0; i < 26; i++) { const y = between(5, 76), x = between(-40, 560); out.push(`<path d="M${f1(x)} ${f1(y)}h${f1(between(60, 220))}" stroke="${i % 2 ? '#fff' : '#000'}" stroke-opacity="${between(0.03, 0.08).toFixed(3)}" stroke-width="${f1(between(0.6, 1.4))}"/>`) }
    for (const x of xs) {
      if (windows) {
        out.push(`<rect x="${x + 3.5}" y="18.5" width="${w - 7}" height="45" rx="9" fill="none" stroke="${grey(0.34)}" stroke-width="7"/><path d="M${x + 9} 65.5h${w - 18}" stroke="#fff" stroke-opacity=".7" stroke-width="2"/><rect x="${x + 6}" y="21" width="${w - 12}" height="40" rx="7" fill="none" stroke="${grey(0.14)}" stroke-width="2.5"/><rect x="${x + 7}" y="22" width="${w - 14}" height="38" rx="6" fill="url(#glass)"/><path d="M${x + w / 2} 22v38" stroke="${grey(0.3)}" stroke-width="5"/><path d="M${x + w / 2 - 2} 22v38" stroke="#fff" stroke-opacity=".35" stroke-width="1.2"/>`)
      } else {
        // A pressed frame with a raised middle.
        out.push(`<rect x="${x}" y="12" width="${w}" height="56" rx="8" fill="${grey(0.44)}"/><rect x="${x + 2}" y="15" width="${w - 4}" height="52" rx="7" fill="url(#in)"/><path d="M${x + 7} 67.5h${w - 14}" stroke="#fff" stroke-opacity=".85" stroke-width="2" stroke-linecap="round"/><rect x="${x + 11}" y="23" width="${w - 22}" height="35" rx="5" fill="#000" opacity=".2" transform="translate(0 2.5)"/><rect x="${x + 11}" y="23" width="${w - 22}" height="34" rx="5" fill="url(#raise)"/><path d="M${x + 15} 24.2h${w - 30}" stroke="#fff" stroke-opacity=".9" stroke-width="1.6" stroke-linecap="round"/>`)
      }
    }
    // Hinge plates over the joint below, screwed on.
    if (kind < 3) for (const x of [160, 311, 462]) out.push(`<rect x="${x - 1}" y="60" width="20" height="24" rx="3" fill="${grey(0.24)}"/><rect x="${x}" y="60" width="18" height="22.5" rx="2.5" fill="url(#chrome)"/><path d="M${x} 79h18" stroke="#000" stroke-opacity=".5" stroke-width="2"/>${[[5, 66], [13, 66]].map(([dx, y]) => `<circle cx="${x + dx}" cy="${y}" r="2.1" fill="${grey(0.2)}"/><circle cx="${x + dx - 0.4}" cy="${y - 0.5}" r="1.3" fill="#fff"/>`).join('')}`)
    // End caps with their rivets.
    for (const x of [0, 626]) out.push(`<rect x="${x}" y="2" width="14" height="78" fill="#000" opacity=".13"/><path d="M${x ? 626 : 14} 3v77" stroke="#000" stroke-opacity=".3" stroke-width="1.4"/>${[14, 40, 66].map((y) => `<circle cx="${x + 7}" cy="${y}" r="3.1" fill="${grey(0.3)}"/><circle cx="${x + 6.4}" cy="${y - 0.8}" r="2.2" fill="${grey(0.98)}"/>`).join('')}`)
    if (kind === 3) out.push(`<rect y="75" width="640" height="9" rx="3" fill="${grey(0.1)}"/><path d="M4 76.5H636" stroke="#fff" stroke-opacity=".25" stroke-width="1.6"/>
<rect x="272" y="27" width="96" height="27" rx="7" fill="#000" opacity=".35" transform="translate(0 4)"/><rect x="272" y="26" width="96" height="27" rx="7" fill="${grey(0.3)}"/><rect x="274.5" y="28" width="91" height="22.5" rx="5.5" fill="url(#chrome)"/><rect x="284" y="34" width="55" height="10.5" rx="5" fill="${grey(0.1)}"/><rect x="286" y="33" width="51" height="7" rx="3.5" fill="url(#chrome)"/><circle cx="353" cy="39.5" r="6.6" fill="${grey(0.16)}"/><circle cx="353" cy="39" r="5" fill="${grey(0.86)}"/><path d="M353 36.5v5" stroke="${grey(0.08)}" stroke-width="2" stroke-linecap="round"/>`)
    // Years of knocks: short scuffs, and grime run down from the frames.
    for (let i = 0; i < 9; i++) { const x = between(20, 610), y = between(8, 72), a = between(-14, 14), b = between(-5, 5); out.push(`<path d="M${f1(x)} ${f1(y)}l${f1(a)} ${f1(b)}" stroke="#000" stroke-opacity=".2" stroke-width="1.5" stroke-linecap="round"/><path d="M${f1(x)} ${f1(y + 1.3)}l${f1(a)} ${f1(b)}" stroke="#fff" stroke-opacity=".35" stroke-width="1" stroke-linecap="round"/>`) }
    return out.join('')
  }
  const drawn = [0, 1, 2, 3].map(section)
  // All four, one above the other, each in its own 640 x 84 of a 640 x 340 sheet (a row is 85 high,
  // so one section's edge never bleeds into the next).
  const panel = () => draw(`<defs>${DOOR_DEFS}</defs>${drawn.map((d, k) => `<g transform="translate(0 ${k * 85})">${d}</g>`).join('')}`, 640, 340, 1024, 544)

  // The same four torn in two down the middle: ragged, bright where the metal parted, curling.
  const torn = () => {
    const rows = drawn.map((d, k) => {
      const n = 13, edge = [], lean = between(-1, 1), at = between(0, 6)
      for (let i = 0; i <= n; i++) edge.push([320 + 17 * Math.sin(at + (i / n) * 5.2) + lean * 14 * (i / n - 0.5) + between(-7, 7), (i / n) * 84 + (i && i < n ? between(-2.6, 2.6) : 0)])
      const line = edge.map(([x, y]) => `${f1(x)} ${f1(y)}`).join('L')
      const side = (left) => {
        const off = left ? -12 : 12
        const path = left ? `M0 0L${line}L0 84Z` : `M640 0L${line}L640 84Z`
        return `<g transform="translate(${off / 2} 0)"><clipPath id="t${k}${left ? 'l' : 'r'}"><path d="${path}"/></clipPath><g clip-path="url(#t${k}${left ? 'l' : 'r'})">${d}<path d="M${line}" fill="none" stroke="#000" stroke-opacity=".28" stroke-width="13" stroke-linejoin="round"/><path d="M${line}" fill="none" stroke="${grey(0.34)}" stroke-width="7.5" stroke-linejoin="round"/><path d="M${line}" fill="none" stroke="#fff" stroke-width="4" stroke-linejoin="round"/></g></g>`
      }
      return `<g transform="translate(0 ${k * 85})">${side(true)}${side(false)}</g>`
    })
    return draw(`<defs>${DOOR_DEFS}</defs>${rows.join('')}`, 640, 340, 1024, 544)
  }

  // A dent hit from inside: the steel pushed out towards you, lit from above, creased where it
  // gave. White is light catching it, black its shade.
  const dent = () => {
    const n = 256, buf = Buffer.alloc(n * n * 4)
    const lobes = Array.from({ length: 5 }, (_, i) => [(i / 5) * Math.PI * 2 + between(-0.45, 0.45), between(0.09, 0.2), between(3.2, 6)])
    const height = (x, y) => {
      const r = Math.hypot(x, y), a = Math.atan2(y, x)
      let h = Math.exp(-((r / 0.42) ** 2)) * 0.9 + Math.exp(-((r / 0.2) ** 2)) * 0.25
      for (const [at, k, sharp] of lobes) {
        const d = Math.abs(Math.atan2(Math.sin(a - at), Math.cos(a - at))) * r
        h += k * Math.exp(-((d * sharp * 2.6) ** 2)) * Math.exp(-(((r - 0.4) / 0.24) ** 2))
      }
      return h
    }
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
      const x = ((i + 0.5) / n) * 2 - 1, y = ((j + 0.5) / n) * 2 - 1, e = 0.012
      const dx = (height(x + e, y) - height(x - e, y)) / (2 * e), dy = (height(x, y + e) - height(x, y - e)) / (2 * e)
      const lit = (dy * 0.86 + dx * 0.34) / Math.sqrt(1 + (dx * dx + dy * dy) * 0.35)
      const fade = Math.max(0, 1 - Math.hypot(x, y) ** 4)
      const o = (j * n + i) * 4, v = lit > 0 ? 255 : 0
      buf[o] = buf[o + 1] = buf[o + 2] = v
      buf[o + 3] = Math.round(255 * Math.min(1, Math.abs(lit) * (lit > 0 ? 0.34 : 0.4)) * fade)
    }
    return sharp(buf, { raw: { width: n, height: n, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  }

  // The door's rails and its roller, in the doorway: whole, or wrenched off the wall with the last
  // of the top section still hanging from them.
  const rails = (broken) => () => {
    const steel = 'url(#r)'
    const rail = (d, flip) => `<g transform="${flip ? 'translate(640 0) scale(-1 1)' : ''}"><path d="${d}" fill="none" stroke="#0b0f1c" stroke-width="22" stroke-linecap="butt" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="#7683a8" stroke-width="17" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="#2a3350" stroke-width="8" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="#c9d3ef" stroke-width="2" stroke-linejoin="round" transform="translate(-6.5 0)"/><path d="${d}" fill="none" stroke="#c9d3ef" stroke-width="5" stroke-dasharray="5 31" transform="translate(6 0)" opacity=".75"/></g>`
    const left = broken ? 'M13 0V132L34 196L15 258V330L46 414' : 'M13 0V420'
    const right = broken ? 'M13 0V214L41 282L13 340V420' : 'M13 0V420'
    const coil = Array.from({ length: 30 }, (_, i) => `<path d="M${74 + i * 16.8} 5l6 20" stroke="#0d1220" stroke-opacity=".75" stroke-width="4"/><path d="M${78 + i * 16.8} 5l6 20" stroke="#fff" stroke-opacity=".35" stroke-width="2"/>`).join('')
    const roller = `<rect x="24" y="4" width="592" height="22" rx="10" fill="#0b0f1c"/><rect x="26" y="5" width="588" height="19" rx="9" fill="${steel}"/>${broken ? '' : coil}${[46, 320, 594].map((x) => `<rect x="${x - 9}" y="0" width="18" height="31" rx="4" fill="#0b0f1c"/><rect x="${x - 7}" y="1" width="14" height="28" rx="3" fill="${steel}"/>`).join('')}`
    const rag = (x0, x1, seedTurn, drop) => {
      const n = Math.round((x1 - x0) / 12), pts = []
      for (let i = 0; i <= n; i++) pts.push([x0 + ((x1 - x0) * i) / n, 34 + drop * (0.35 + 0.65 * Math.sin((i / n) * Math.PI)) * (0.8 + 0.25 * Math.sin(i * 0.9 + x0)) * between(0.88, 1.12)])
      const line = pts.map((p) => p.map(f1).join(' ')).join('L')
      const d = `M${x0} 20L${line}L${x1} 20Z`
      return `<g transform="rotate(${seedTurn} ${(x0 + x1) / 2} 20)"><path d="${d}" fill="#0b0f1c" transform="translate(0 5)"/><clipPath id="g${x0}"><path d="${d}"/></clipPath><g clip-path="url(#g${x0})"><g transform="translate(0 18)">${drawn[1]}</g><rect width="640" height="200" fill="#232c4c" opacity=".55"/><rect width="640" height="44" fill="#05070f" opacity=".35"/></g><path d="M${line}" fill="none" stroke="#b9c5e8" stroke-width="2.6" stroke-linejoin="round"/></g>`
    }
    return draw(`<defs>${DOOR_DEFS}<linearGradient id="r" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#aab6d8"/><stop offset=".4" stop-color="#5b688c"/><stop offset="1" stop-color="#222a42"/></linearGradient></defs>${rail(left)}${rail(right, true)}${roller}${broken ? rag(28, 176, 4, 40) + rag(452, 612, -5, 54) : ''}`, 640, 420, 1024, 672)
  }

  // Light thrown out of the doorway across the drive, 1280 x 270: bright at the sill, spreading and
  // softening as it goes.
  const spill = () => {
    const w = 1024, h = 256, buf = Buffer.alloc(w * h * 4, 255)
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const y = (j + 0.5) / h, x = Math.abs(((i + 0.5) / w) * 2 - 1)
      const half = 0.5 + 0.44 * y, soft = 0.03 + 0.26 * y
      const across = 1 / (1 + Math.exp((x - half + soft * 0.4) / (soft * 0.24)))
      const edge = Math.min(1, (1 - x) / 0.06)
      buf[(j * w + i) * 4 + 3] = Math.round(255 * across * edge * (1 - y) ** 1.5 * Math.min(1, y / 0.03) * 0.95)
    }
    return sharp(buf, { raw: { width: w, height: h, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  }

  // The gold question mark on the card's back, drawn: a picture grows smoothly where letters jump.
  const mark = () => draw(`<defs><linearGradient id="q" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#ffe98a"/><stop offset=".55" stop-color="#ffd84a"/><stop offset="1" stop-color="#f3a51d"/></linearGradient></defs>
${[['#14213d', 58, 0], ['url(#q)', 34, 0]].map(([c, sw]) => `<g fill="none" stroke="${c}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"><path d="M88 92C88 58 108 44 132 44C160 44 176 62 176 86C176 112 158 120 144 132C134 141 132 148 132 160"/><circle cx="132" cy="208" r="${(sw + 5) / 2}" fill="${sw > 40 ? c : '#f5b02a'}" stroke="none"/></g>`).join('')}<path d="M95 78C100 60 114 52 130 52" fill="none" stroke="#fff" stroke-opacity=".75" stroke-width="7" stroke-linecap="round"/>`, 256, 256, 256, 256)

  // Four torn scraps of the door, 256 to a cell: pressed ribs, bright torn edges, a bent corner.
  const bits = () => {
    const shapes = [
      [[22, 70], [92, 40], [150, 58], [232, 44], [214, 110], [236, 168], [160, 190], [108, 176], [40, 204], [52, 134]],
      [[60, 26], [170, 20], [206, 88], [190, 150], [222, 226], [128, 206], [84, 236], [48, 160], [70, 104]],
      [[18, 108], [70, 84], [126, 100], [190, 74], [240, 96], [226, 150], [170, 146], [118, 178], [62, 158], [30, 170]],
      [[72, 40], [140, 62], [212, 48], [196, 118], [224, 170], [150, 214], [90, 198], [36, 214], [58, 142], [30, 92]],
    ]
    const cells = shapes.map((pts, i) => {
      const d = `M${pts.map((p) => p.join(' ')).join('L')}Z`
      const turn = [-8, 78, 6, -30][i]
      let ribs = ''
      for (let y = -40; y < 300; y += 92) ribs += `<rect x="-60" y="${y}" width="380" height="60" fill="${grey(0.66)}"/><path d="M-60 ${y + 61}H320" stroke="#fff" stroke-opacity=".9" stroke-width="3"/><path d="M-60 ${y - 1}H320" stroke="#000" stroke-opacity=".4" stroke-width="4"/>`
      const [a, b, c] = pts
      return `<g transform="translate(${(i % 2) * 256} ${Math.floor(i / 2) * 256})"><clipPath id="c${i}"><path d="${d}"/></clipPath><path d="${d}" transform="translate(3 7)" fill="${grey(0.2)}" stroke="${grey(0.2)}" stroke-width="5" stroke-linejoin="round"/><g clip-path="url(#c${i})"><rect width="256" height="256" fill="${grey(0.8)}"/><g transform="rotate(${turn} 128 128)">${ribs}</g><path d="M${a.join(' ')}L${b.join(' ')}L${c.join(' ')}L${(b[0] + 14)} ${b[1] + 44}Z" fill="#fff" opacity=".5"/></g><path d="${d}" fill="none" stroke="#fff" stroke-width="4" stroke-linejoin="round"/></g>`
    })
    return draw(cells.join(''), 512, 512, 512, 512)
  }

  // Cracks running up a wall from its middle, forking (white: light comes through them).
  const crack = () => {
    let d = ''
    const run = (x, y, a, len, w) => {
      let path = `M${f1(x)} ${f1(y)}`
      for (let k = 0; k < len; k++) {
        a += (k % 2 ? 1 : -1) * between(0.35, 0.95)
        x += Math.cos(a) * 27; y += Math.sin(a) * 27
        path += `L${f1(x)} ${f1(y)}`
        if (w > 2.4 && rnd() < 0.24) run(x, y, a + (rnd() < 0.5 ? 0.9 : -0.9), Math.ceil(len * 0.45), w * 0.55)
        a = a * 0.8 + base * 0.2
      }
      d += `<path d="${path}" stroke-width="${f1(w)}"/>`
    }
    let base = 0
    for (const [a, len, w] of [[-1.2, 6, 11], [0.35, 5, 9], [1.7, 6, 10], [2.8, 5, 8], [-2.4, 4, 8]]) { base = a; run(256, 256, a, len, w) }
    const g = (extra) => `<g fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round" ${extra}>${d}</g>`
    return draw(`<defs><filter id="g" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="9"/></filter></defs>${g('filter="url(#g)" opacity=".7"')}${g('').replace('stroke="#fff"', 'stroke="#000"').replace(/stroke-width="([\d.]+)"/g, (_, w) => `stroke-width="${f1(+w * 2 + 3)}"`)}${g('')}`, 512, 512, 512, 512)
  }

  // The room behind, 640 x 420, lit from above; its middle stays clear for the prize.
  const room = () => {
    const tyre = (x, y) => `<rect x="${x}" y="${y}" width="92" height="31" rx="12" fill="#0d0f1a"/><rect x="${x + 5}" y="${y + 3}" width="82" height="6" rx="3" fill="#fff" opacity=".2"/>${[0, 1, 2, 3, 4, 5].map((i) => `<path d="M${x + 14 + i * 13} ${y + 13}v11" stroke="#fff" stroke-opacity=".12" stroke-width="3"/>`).join('')}`
    let slats = ''
    for (let x = 0; x < 640; x += 32) slats += `<path d="M${x} 0V292" stroke="#000" stroke-opacity=".2" stroke-width="3"/><path d="M${x + 3} 0V292" stroke="#fff" stroke-opacity=".08" stroke-width="2"/>`
    let tiles = ''
    for (let i = -8; i <= 8; i++) tiles += `<path d="M${320 + i * 52} 292L${320 + i * 104} 420" stroke="#000" stroke-opacity=".22" stroke-width="3"/>`
    for (const y of [312, 344, 388]) tiles += `<path d="M0 ${y}H640" stroke="#000" stroke-opacity=".22" stroke-width="3"/>`
    const can = (x, y, h, c) => `<rect x="${x}" y="${y - h}" width="17" height="${h}" rx="3" fill="${c}"/><rect x="${x + 3}" y="${y - h + 6}" width="4" height="${h - 11}" rx="2" fill="#fff" opacity=".35"/>`
    const shelf = (y) => `<rect x="8" y="${y}" width="126" height="9" rx="2" fill="#171b2c"/><rect x="8" y="${y}" width="126" height="2.6" fill="#fff" opacity=".25"/>`
    const drawer = (y) => `<rect x="510" y="${y}" width="112" height="24" rx="4" fill="#5b6484"/><rect x="510" y="${y}" width="112" height="4" rx="2" fill="#fff" opacity=".3"/><rect x="546" y="${y + 10}" width="40" height="6" rx="3" fill="#dfe6fb"/>`
    return draw(`<defs><linearGradient id="w" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#aab4d6"/><stop offset="1" stop-color="#6a7498"/></linearGradient><linearGradient id="f" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#4a5270"/><stop offset="1" stop-color="#8d98bc"/></linearGradient><linearGradient id="sh" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#050711" stop-opacity=".75"/><stop offset=".2" stop-color="#050711" stop-opacity=".12"/><stop offset=".8" stop-color="#050711" stop-opacity=".12"/><stop offset="1" stop-color="#050711" stop-opacity=".75"/></linearGradient><linearGradient id="t" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#050711" stop-opacity=".7"/><stop offset=".2" stop-color="#050711" stop-opacity="0"/></linearGradient></defs>
<rect width="640" height="292" fill="url(#w)"/>${slats}<rect y="292" width="640" height="128" fill="url(#f)"/>${tiles}<rect y="286" width="640" height="8" fill="#232940"/><rect y="196" width="640" height="15" fill="#fff" opacity=".28"/><rect y="215" width="640" height="5" fill="#fff" opacity=".22"/>
${[196, 444].map((x) => `<path d="M${x - 54} 292L${x - 17} 56H${x + 17}L${x + 54} 292Z" fill="#fff" opacity=".13"/><path d="M${x} 0V34" stroke="#0d1120" stroke-width="4"/><path d="M${x - 24} 56C${x - 22} 38 ${x - 10} 32 ${x} 32C${x + 10} 32 ${x + 22} 38 ${x + 24} 56Z" fill="#1b2136"/><rect x="${x - 19}" y="55" width="38" height="5" rx="2.5" fill="#fff"/>`).join('')}
<path d="M140 356l15 -43h9l15 43z" fill="#39425f"/><path d="M147 336h25l-3 -10h-19z" fill="#fff" opacity=".75"/><rect x="133" y="353" width="53" height="7" rx="3" fill="#1b2136"/><rect x="446" y="318" width="38" height="44" rx="6" fill="#2a3350"/><path d="M451 325l28 30M479 325l-28 30" stroke="#8c97bd" stroke-width="4" opacity=".7"/><rect x="455" y="308" width="21" height="12" rx="4" fill="none" stroke="#2a3350" stroke-width="5"/>
${shelf(96)}${shelf(170)}${can(16, 96, 40, '#c9d2ee')}${can(38, 96, 32, '#7f8ab0')}${can(60, 96, 44, '#eef2ff')}<rect x="86" y="62" width="42" height="34" rx="4" fill="#4d5778"/><rect x="86" y="73" width="42" height="6" fill="#dfe6fb" opacity=".7"/>${can(100, 170, 42, '#c9d2ee')}<rect x="16" y="132" width="74" height="38" rx="6" fill="#59638a"/><rect x="42" y="124" width="22" height="10" rx="4" fill="none" stroke="#1a2036" stroke-width="4"/>
${[0, 1, 2, 3].map((i) => tyre(22 + (i % 2) * 4, 322 - i * 31)).join('')}
<rect x="500" y="40" width="126" height="118" rx="7" fill="#3a4363"/><rect x="504" y="44" width="118" height="110" rx="5" fill="#8c97bd" opacity=".5"/>
<g stroke="#e8edff" stroke-width="7" stroke-linecap="round" fill="none"><path d="M522 68V132"/><path d="M548 74V126"/><path d="M574 70V136"/></g><path d="M514 58a10 10 0 1 0 16 0l-3 9h-10z" fill="#e8edff"/><path d="M541 62h14v16h-14z" fill="#1c2238"/><path d="M564 60h22l-4 14h-14z" fill="#e8edff"/><path d="M600 62v44M600 106l-5 30h10z" stroke="#1c2238" stroke-width="6" fill="#1c2238" stroke-linejoin="round"/>
<rect x="502" y="210" width="128" height="138" rx="8" fill="#2c3350"/>${drawer(220)}${drawer(250)}${drawer(280)}${drawer(310)}<circle cx="522" cy="352" r="10" fill="#0d0f1a"/><circle cx="610" cy="352" r="10" fill="#0d0f1a"/>
<rect width="640" height="420" fill="url(#sh)"/><rect width="640" height="420" fill="url(#t)"/>`, 640, 420, 1024, 672)
  }

  return { garagewall: wall, garagepanel: panel, garagetorn: torn, garagedent: dent, garagebits: bits, garagecrack: crack, garageroom: room, garagerails: rails(false), garagewreck: rails(true), garagespill: spill, garagemark: mark }
}
