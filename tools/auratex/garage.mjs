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
${lamp(222)}${lamp(1058)}
<rect x="282" y="688" width="716" height="14" rx="4" fill="#161c30"/><path d="M288 690H992" stroke="#fff" stroke-opacity=".14" stroke-width="2"/></g>`, 1280, 960, 1024, 768)
  }

  // One section of the door, 640 x 84: pressed panels between its hinges, a rubber lip below.
  const panel = () => {
    let boxes = '', marks = ''
    for (let i = 0; i < 4; i++) {
      const x = 22 + i * 151
      boxes += `<rect x="${x}" y="15" width="143" height="50" rx="7" fill="${grey(0.5)}"/><rect x="${x + 2.5}" y="18.5" width="138" height="45" rx="6" fill="url(#in)"/><path d="M${x + 8} 62.5H${x + 135}" stroke="#fff" stroke-opacity=".75" stroke-width="2.4" stroke-linecap="round"/><path d="M${x + 8} 41H${x + 135}" stroke="#000" stroke-opacity=".13" stroke-width="3"/><path d="M${x + 8} 43.5H${x + 135}" stroke="#fff" stroke-opacity=".35" stroke-width="2"/>`
    }
    for (let i = 0; i < 16; i++) { const x = between(20, 610), y = between(10, 70); marks += `<path d="M${f1(x)} ${f1(y)}l${f1(between(-16, 16))} ${f1(between(-6, 6))}" stroke="${rnd() < 0.5 ? '#fff' : '#000'}" stroke-opacity="${between(0.1, 0.24).toFixed(2)}" stroke-width="1.5" stroke-linecap="round"/>` }
    const rivet = (x, y) => `<circle cx="${x}" cy="${y}" r="3.6" fill="${grey(0.36)}"/><circle cx="${x - 0.6}" cy="${y - 0.9}" r="2.7" fill="${grey(0.95)}"/>`
    return draw(`<defs><linearGradient id="face" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="${grey(1)}"/><stop offset=".08" stop-color="${grey(0.86)}"/><stop offset=".86" stop-color="${grey(0.68)}"/><stop offset=".93" stop-color="${grey(0.42)}"/><stop offset="1" stop-color="${grey(0.2)}"/></linearGradient><linearGradient id="in" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="${grey(0.6)}"/><stop offset="1" stop-color="${grey(0.8)}"/></linearGradient></defs>
<rect width="640" height="84" rx="4" fill="url(#face)"/>${boxes}${marks}${[10, 163, 314, 465, 630].map((x) => rivet(x, 20) + rivet(x, 58)).join('')}`, 640, 84, 1024, 136)
  }

  // A dent hit from inside: the metal pushed out towards you, creased round it.
  const dent = () => {
    let creases = ''
    for (let i = 0; i < 9; i++) {
      const a = (i / 9) * Math.PI * 2 + between(-0.2, 0.2), r = between(50, 82), b = a + between(-0.16, 0.16)
      const [x0, y0, x1, y1] = [128 + Math.cos(a) * 34, 128 + Math.sin(a) * 28, 128 + Math.cos(b) * r, 128 + Math.sin(b) * r * 0.8]
      creases += `<path d="M${f1(x0)} ${f1(y0)}L${f1(x1)} ${f1(y1)}" stroke="#000" stroke-opacity=".32" stroke-width="5" stroke-linecap="round"/><path d="M${f1(x0)} ${f1(y0 - 4)}L${f1(x1)} ${f1(y1 - 3)}" stroke="#fff" stroke-opacity=".5" stroke-width="3" stroke-linecap="round"/>`
    }
    return draw(`<defs><radialGradient id="d"><stop offset="0" stop-color="#000" stop-opacity=".5"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient><radialGradient id="l"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".5" stop-color="#fff" stop-opacity=".4"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><filter id="b"><feGaussianBlur stdDeviation="1.6"/></filter></defs>
<ellipse cx="128" cy="146" rx="112" ry="84" fill="url(#d)"/><g filter="url(#b)">${creases}</g><ellipse cx="126" cy="116" rx="60" ry="46" fill="url(#l)"/>`, 256, 256, 256, 256)
  }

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
      for (let y = -40; y < 300; y += 44) ribs += `<rect x="-60" y="${y}" width="380" height="24" fill="${grey(0.58)}"/><path d="M-60 ${y + 25}H320" stroke="#fff" stroke-opacity=".85" stroke-width="3"/><path d="M-60 ${y - 1}H320" stroke="#000" stroke-opacity=".28" stroke-width="3"/>`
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
<rect width="640" height="292" fill="url(#w)"/>${slats}<rect y="292" width="640" height="128" fill="url(#f)"/>${tiles}<rect y="286" width="640" height="8" fill="#232940"/>
${shelf(96)}${shelf(170)}${can(16, 96, 40, '#c9d2ee')}${can(38, 96, 32, '#7f8ab0')}${can(60, 96, 44, '#eef2ff')}<rect x="86" y="62" width="42" height="34" rx="4" fill="#4d5778"/><rect x="86" y="73" width="42" height="6" fill="#dfe6fb" opacity=".7"/>${can(100, 170, 42, '#c9d2ee')}<rect x="16" y="132" width="74" height="38" rx="6" fill="#59638a"/><rect x="42" y="124" width="22" height="10" rx="4" fill="none" stroke="#1a2036" stroke-width="4"/>
${[0, 1, 2, 3].map((i) => tyre(22 + (i % 2) * 4, 322 - i * 31)).join('')}
<rect x="500" y="40" width="126" height="118" rx="7" fill="#3a4363"/><rect x="504" y="44" width="118" height="110" rx="5" fill="#8c97bd" opacity=".5"/>
<g stroke="#e8edff" stroke-width="7" stroke-linecap="round" fill="none"><path d="M522 68V132"/><path d="M548 74V126"/><path d="M574 70V136"/></g><path d="M514 58a10 10 0 1 0 16 0l-3 9h-10z" fill="#e8edff"/><path d="M541 62h14v16h-14z" fill="#1c2238"/><path d="M564 60h22l-4 14h-14z" fill="#e8edff"/><path d="M600 62v44M600 106l-5 30h10z" stroke="#1c2238" stroke-width="6" fill="#1c2238" stroke-linejoin="round"/>
<rect x="502" y="210" width="128" height="138" rx="8" fill="#2c3350"/>${drawer(220)}${drawer(250)}${drawer(280)}${drawer(310)}<circle cx="522" cy="352" r="10" fill="#0d0f1a"/><circle cx="610" cy="352" r="10" fill="#0d0f1a"/>
<rect width="640" height="420" fill="url(#sh)"/><rect width="640" height="420" fill="url(#t)"/>`, 640, 420, 1024, 672)
  }

  return { garagewall: wall, garagepanel: panel, garagedent: dent, garagebits: bits, garagecrack: crack, garageroom: room }
}
