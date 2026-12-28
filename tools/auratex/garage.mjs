// The garage the Lucky Roll's new best comes out of (client/Popups/RollShow): the wall and its
// doorway at night, one steel section of the roller door, what flies when it goes, and the room behind.
// The wall and the room are drawn to RollShow's own units: the doorway is 640 x 420, in the middle.
// The door, the dents, the scraps and the cracks are white and grey, for the show to colour.

export function garage({ sharp }) {
  let s = 97
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  const between = (a, b) => a + rnd() * (b - a)
  const f1 = (v) => v.toFixed(1)
  const pick = (list) => list[Math.floor(rnd() * list.length)]
  const grey = (v) => { const c = Math.round(Math.min(1, Math.max(0, v)) * 255); return `rgb(${c},${c},${c})` }
  const draw = (body, vw, vh, w, h, box = `0 0 ${vw} ${vh}`) => sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${box}">${body}</svg>`), { density: 72 }).resize(w, h, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer()

  // The front of the garage, lit for the night: 1760 x 900, the doorway from (320, 270) to (960, 690).
  // Drawn once and cut in two (a picture can be 1024 across at most), the right half melting into the
  // left where they meet, and with more wall above it and more drive below.
  const scene = () => {
    const ink = '#0b0f1c'
    let blocks = ''
    for (let row = -12; row < 18; row++) for (let col = -4; col < 17; col++) {
      const x = col * 96 + ((row + 12) % 2) * 48, y = row * 40 - 30
      const low = y > 545 // (the wall's painted up to here)
      const v = between(-8, 8), warm = rnd() < 0.12 ? 10 : 0
      const c = (low ? [40 + v, 58 + v, 88 + v] : [70 + v + warm, 76 + v, 102 + v - warm * 0.4]).map(Math.round)
      blocks += `<rect x="${x + 2}" y="${y + 2}" width="92" height="36" rx="4" fill="rgb(${c})"/><path d="M${x + 5} ${y + 3.5}H${x + 91}" stroke="#fff" stroke-opacity=".13" stroke-width="2"/><path d="M${x + 3.5} ${y + 5}V${y + 34}" stroke="#fff" stroke-opacity=".06" stroke-width="2"/><path d="M${x + 5} ${y + 36.5}H${x + 91}" stroke="#000" stroke-opacity=".28" stroke-width="2.4"/>`
      if (rnd() < 0.4) blocks += `<path d="M${f1(x + between(10, 70))} ${f1(y + between(9, 28))}l${f1(between(5, 14))} ${f1(between(-3, 3))}" stroke="#000" stroke-opacity=".2" stroke-width="2.4" stroke-linecap="round"/>`
      if (rnd() < 0.07) { const a = f1(x + between(12, 60)); blocks += `<path d="M${a} ${y + 3}l9 0l-3 7l-8 2z" fill="#000" opacity=".3"/>` } // (a chipped corner)
    }
    const stripe = `<rect x="-400" y="541" width="2200" height="13" fill="#c8a24a" opacity=".62"/><path d="M-400 542.5H1800" stroke="#fff" stroke-opacity=".3" stroke-width="2"/><path d="M-400 553H1800" stroke="#000" stroke-opacity=".3" stroke-width="2"/>`
    // The drive: slabs running away from you, worn, with tyre marks into the garage and an old stain.
    let floor = ''
    for (let i = -14; i <= 14; i++) floor += `<path d="M${640 + i * 92} 694L${640 + i * 352} 1400" stroke="#070a14" stroke-opacity=".5" stroke-width="3"/><path d="M${643 + i * 92} 694L${645 + i * 352} 1400" stroke="#fff" stroke-opacity=".05" stroke-width="2"/>`
    for (const y of [726, 778, 862, 990, 1178]) floor += `<path d="M-400 ${y}H1800" stroke="#070a14" stroke-opacity=".46" stroke-width="3"/><path d="M-400 ${y + 3}H1800" stroke="#fff" stroke-opacity=".08" stroke-width="2"/>`
    for (let i = 0; i < 70; i++) { const x = between(-300, 1600), y = between(702, 925); floor += `<ellipse cx="${f1(x)}" cy="${f1(y)}" rx="${f1(between(2, 7))}" ry="${f1(between(0.8, 2))}" fill="${i % 3 ? '#000' : '#fff'}" opacity="${i % 3 ? 0.2 : 0.09}"/>` }
    for (const [a, b] of [[500, 372], [780, 908]]) floor += `<path d="M${a - 20} 694L${b - 52} 950h84L${a + 16} 694Z" fill="#05070f" opacity=".3" filter="url(#haze)"/>${Array.from({ length: 13 }, (_, i) => { const k = (i / 13) ** 1.5, y = 702 + k * 240, x = a + (b - a) * ((y - 694) / 256), w = 12 + 20 * k; return `<path d="M${f1(x - w)} ${f1(y)}l${f1(w)} ${f1(3 + 6 * k)}l${f1(w)} ${f1(-3 - 6 * k)}" fill="none" stroke="#04060d" stroke-opacity=".34" stroke-width="${f1(2 + 4 * k)}"/>` }).join('')}`
    floor += `<path d="M560 800c40 -16 110 -14 134 2c26 16 -6 30 -58 32c-60 2 -112 -18 -76 -34z" fill="#04060d" opacity=".36" filter="url(#haze)"/>`
    // The step over the sill, striped for the cars.
    let hazard = ''
    for (let x = 262; x < 1030; x += 34) hazard += `<path d="M${x} 708l12 -15h17l-12 15z" fill="#e0b13e"/>`
    const post = (x, flip) => {
      let rivets = ''
      for (let y = 284; y < 690; y += 37) rivets += `<circle cx="${x + 16}" cy="${y}" r="4.8" fill="#121728"/><circle cx="${x + 15.2}" cy="${y - 1.2}" r="3.6" fill="#a3b0d4"/><circle cx="${x + 14.4}" cy="${y - 2.2}" r="1.3" fill="#fff" opacity=".8"/>`
      let bars = ''
      for (let y = 596; y < 700; y += 26) bars += `<path d="M${x} ${y + 22}l32 -18v13l-32 18z" fill="#e0b13e"/>`
      return `<rect x="${x - 4}" y="258" width="40" height="438" rx="6" fill="${ink}"/><rect x="${x}" y="262" width="32" height="430" rx="4" fill="url(#post)"/><g clip-path="inset(0 0 0 0)"><clipPath id="p${x}"><rect x="${x}" y="596" width="32" height="96"/></clipPath><g clip-path="url(#p${x})"><rect x="${x}" y="596" width="32" height="96" fill="#1b2034"/>${bars}<rect x="${x}" y="596" width="32" height="96" fill="url(#post)" opacity=".34"/></g></g>${rivets}<path d="M${x + (flip ? 30 : 2)} 266V690" stroke="#dbe4ff" stroke-opacity=".5" stroke-width="2"/><rect x="${x - 7}" y="678" width="46" height="18" rx="4" fill="${ink}"/><rect x="${x - 4}" y="680" width="40" height="12" rx="3" fill="url(#steel)"/>`
    }
    const lamp = (x) => `<path d="M${x} 306V-500" stroke="${ink}" stroke-width="11"/><path d="M${x} 306V-500" stroke="#56628a" stroke-width="7"/><path d="M${x - 2} 306V-500" stroke="#b7c3e6" stroke-opacity=".55" stroke-width="1.6"/>${[96, 222].map((y) => `<rect x="${x - 12}" y="${y}" width="24" height="11" rx="3" fill="${ink}"/><rect x="${x - 10}" y="${y + 1.5}" width="20" height="7" rx="2.5" fill="#6a779d"/>`).join('')}
<rect x="${x - 34}" y="306" width="68" height="124" rx="15" fill="#000" opacity=".4" filter="url(#haze)"/><rect x="${x - 15}" y="298" width="30" height="20" rx="6" fill="${ink}"/><rect x="${x - 12}" y="300" width="24" height="14" rx="4" fill="url(#steel)"/><rect x="${x - 27}" y="314" width="54" height="108" rx="14" fill="${ink}"/><rect x="${x - 23}" y="318" width="46" height="100" rx="11" fill="url(#steel)"/><rect x="${x - 16}" y="326" width="32" height="84" rx="8" fill="${ink}"/>`
    // (Over the lamp's glass, which the show lights: the cage round it.)
    const sign = `
${[410, 640, 870].map((x) => `<path d="M${x} 170C${x} 132 ${x} 118 ${x + 2} 104" fill="none" stroke="${ink}" stroke-width="10"/><path d="M${x} 170C${x} 132 ${x} 118 ${x + 2} 104" fill="none" stroke="#8492ba" stroke-width="5"/><path d="M${x - 34} 116C${x - 30} 92 ${x - 14} 84 ${x + 2} 84C${x + 18} 84 ${x + 34} 92 ${x + 38} 116Z" fill="${ink}"/><path d="M${x - 29} 112C${x - 25} 95 ${x - 12} 89 ${x + 2} 89C${x + 16} 89 ${x + 29} 95 ${x + 33} 112Z" fill="#b0483f"/><path d="M${x - 20} 104C${x - 14} 95 ${x - 6} 93 ${x + 2} 92.500" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="3" stroke-linecap="round"/><ellipse cx="${x + 2}" cy="115" rx="30" ry="4.500" fill="#ffe9b8"/>`).join('')}
<rect x="266" y="158" width="748" height="126" rx="20" fill="#000" opacity=".5" filter="url(#haze)"/><rect x="272" y="162" width="736" height="112" rx="19" fill="${ink}"/><rect x="276" y="165" width="728" height="105" rx="17" fill="url(#steel)"/><path d="M292 168.500H988" stroke="#e6edff" stroke-opacity=".75" stroke-width="2.500" stroke-linecap="round"/><rect x="286" y="173" width="708" height="90" rx="13" fill="#8c3a37"/><rect x="286" y="173" width="708" height="90" rx="13" fill="url(#red)"/>
<rect x="306" y="191" width="668" height="54" rx="9" fill="${ink}"/><rect x="309" y="194" width="662" height="48" rx="7" fill="url(#board)"/><path d="M314 195.500H966" stroke="#000" stroke-opacity=".6" stroke-width="4"/>${Array.from({ length: 16 }, (_, i) => `<path d="M${330 + i * 41.300} 194V242" stroke="#fff" stroke-opacity=".035" stroke-width="2"/>`).join('')}<path d="M309 218H971" stroke="#000" stroke-opacity=".25" stroke-width="2"/><path d="M312 194L470 194L420 242L309 242V200Z" fill="#fff" opacity=".045"/>
${BULBS.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="7" fill="${ink}"/><circle cx="${x}" cy="${y}" r="5" fill="#6d6257"/><circle cx="${x - 1.4}" cy="${y - 1.6}" r="1.7" fill="#fff" opacity=".6"/>`).join('')}`

    // ── What stands about ──
    const shade = (x, y, w) => `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="9" fill="#000" opacity=".5" filter="url(#haze)"/>`
    const tyre = (x, y, w = 98) => `<rect x="${x}" y="${y}" width="${w}" height="34" rx="14" fill="${ink}"/><rect x="${x + 2.5}" y="${y + 2.5}" width="${w - 5}" height="29" rx="12" fill="url(#rubber)"/><path d="M${x + 13} ${y + 5}H${x + w - 13}" stroke="#aebbe0" stroke-opacity=".55" stroke-width="2.4" stroke-linecap="round"/>${Array.from({ length: 9 }, (_, i) => `<path d="M${x + 11 + (i * (w - 22)) / 8} ${y + 12}l${i % 2 ? 5 : -5} 6l${i % 2 ? -5 : 5} 7" fill="none" stroke="#05070e" stroke-width="3" stroke-linejoin="round"/>`).join('')}`
    const drawers = (x, y, w, rows, c) => rows.map((h, i) => { const top = y + rows.slice(0, i).reduce((a, b) => a + b + 4, 0); return `<rect x="${x}" y="${top}" width="${w}" height="${h}" rx="4" fill="#000" opacity=".4"/><rect x="${x + 1}" y="${top}" width="${w - 2}" height="${h - 2}" rx="3.500" fill="${c}"/><path d="M${x + 4} ${top + 1.6}H${x + w - 4}" stroke="#fff" stroke-opacity=".45" stroke-width="1.800"/><rect x="${x + w * 0.2}" y="${top + h * 0.38}" width="${w * 0.6}" height="6" rx="3" fill="${ink}"/><rect x="${x + w * 0.2}" y="${top + h * 0.38 - 1}" width="${w * 0.6}" height="4" rx="2" fill="#d5def6"/>` }).join('')
    const chest = `${shade(1184, 694, 86)}<rect x="1108" y="506" width="152" height="174" rx="9" fill="${ink}"/><rect x="1112" y="510" width="144" height="166" rx="7" fill="#7e2d33"/><rect x="1112" y="510" width="20" height="166" rx="7" fill="#fff" opacity=".07"/>${drawers(1120, 518, 128, [20, 20, 26, 30, 38], '#c4474a')}
<rect x="1104" y="498" width="160" height="13" rx="4" fill="${ink}"/><rect x="1107" y="500" width="154" height="8" rx="3" fill="#8e9bc2"/><path d="M1110 501.500H1258" stroke="#fff" stroke-opacity=".6" stroke-width="1.800"/>${[1130, 1238].map((x) => `<circle cx="${x}" cy="686" r="10" fill="${ink}"/><circle cx="${x}" cy="686" r="4.500" fill="#8290b6"/>`).join('')}
<rect x="1120" y="458" width="50" height="41" rx="5" fill="${ink}"/><rect x="1123" y="461" width="44" height="37" rx="4" fill="#3f8f6d"/><path d="M1127 462.500h36" stroke="#fff" stroke-opacity=".5" stroke-width="2"/><path d="M1130 470l30 20M1160 470l-30 20" stroke="#fff" stroke-opacity=".28" stroke-width="4"/><path d="M1129 461v-8h22v8" fill="none" stroke="${ink}" stroke-width="5"/><rect x="1155" y="450" width="9" height="11" rx="2" fill="#e0b13e"/>
<path d="M1196 499v-22l8 -9h16l8 9v22z" fill="${ink}"/><path d="M1199 498v-20l7 -7h12l7 7v20z" fill="#d9943a"/><path d="M1220 471l20 -14" stroke="${ink}" stroke-width="6" stroke-linecap="round"/><path d="M1220 471l20 -14" stroke="#c7d1ec" stroke-width="3" stroke-linecap="round"/><path d="M1203 480v14" stroke="#fff" stroke-opacity=".5" stroke-width="3" stroke-linecap="round"/>`
    const cone = (x) => `${shade(x, 694, 38)}<rect x="${x - 36}" y="682" width="72" height="13" rx="4" fill="${ink}"/><rect x="${x - 33}" y="684" width="66" height="8" rx="3" fill="#b9502c"/><path d="M${x - 24} 685L${x - 7} 612h14L${x + 24} 685Z" fill="${ink}"/><path d="M${x - 20} 683L${x - 5} 616h10L${x + 20} 683Z" fill="url(#cone)"/><path d="M${x - 14.500} 659L${x - 10.800} 643h21.600L${x + 14.500} 659Z" fill="#eef2ff"/><path d="M${x - 8.500} 632L${x - 6.200} 622h12.400L${x + 8.500} 632Z" fill="#eef2ff"/><path d="M${x - 11} 676L${x - 1} 620" stroke="#fff" stroke-opacity=".4" stroke-width="3" stroke-linecap="round"/>`
    // The board the tools hang on.
    const spanner = (x, y, l, a) => `<g transform="translate(${x} ${y}) rotate(${a})">${[['#0b0f1c', 5], ['#c2cdea', 0]].map(([c, g]) => `<path d="M0 14V${l - 12}" stroke="${c}" stroke-width="${9 + g}" stroke-linecap="round"/><path d="M-10 -2A12 12 0 1 0 10 -2L5 8H-5Z" fill="${c}" stroke="${c}" stroke-width="${g}" stroke-linejoin="round"/><circle cy="${l - 4}" r="10" fill="${c}" stroke="${c}" stroke-width="${g}"/>`).join('')}<circle cy="${l - 4}" r="4.500" fill="#2a3350"/><path d="M-2.500 18V${l - 18}" stroke="#fff" stroke-opacity=".7" stroke-width="2"/></g>`
    const tools = `<rect x="6" y="330" width="176" height="140" rx="9" fill="#000" opacity=".4" filter="url(#haze)"/><rect x="4" y="322" width="176" height="140" rx="9" fill="${ink}"/><rect x="8" y="326" width="168" height="132" rx="6" fill="#8a6844"/><rect x="8" y="326" width="168" height="132" rx="6" fill="url(#top2)"/>${Array.from({ length: 84 }, (_, i) => `<circle cx="${20 + (i % 12) * 13.200}" cy="${338 + Math.floor(i / 12) * 18}" r="1.900" fill="#2b2016" opacity=".7"/>`).join('')}<path d="M10 328H174" stroke="#fff" stroke-opacity=".35" stroke-width="2"/>
${spanner(34, 356, 84, 0)}${spanner(64, 356, 66, 0)}${spanner(90, 356, 50, 0)}
<path d="M124 352v84" stroke="${ink}" stroke-width="14" stroke-linecap="round"/><path d="M124 368v68" stroke="#c0454a" stroke-width="9" stroke-linecap="round"/><path d="M106 342h32l6 6v12h-38z" fill="${ink}"/><path d="M109 345h28l4 4v8h-32z" fill="#c2cdea"/><path d="M111 347h24" stroke="#fff" stroke-width="2"/>
<path d="M158 344v46" stroke="${ink}" stroke-width="9" stroke-linecap="round"/><path d="M158 344v46" stroke="#c2cdea" stroke-width="4.500" stroke-linecap="round"/><rect x="149" y="392" width="18" height="42" rx="7" fill="${ink}"/><rect x="152" y="395" width="12" height="36" rx="5" fill="#e0b13e"/>`
    const bench = `${shade(92, 694, 118)}<rect x="-14" y="560" width="14" height="132" fill="${ink}"/><rect x="164" y="560" width="14" height="132" fill="${ink}"/><rect x="-11" y="560" width="8" height="130" fill="#6e7ca4"/><rect x="167" y="560" width="8" height="130" fill="#6e7ca4"/><rect x="-6" y="640" width="180" height="11" rx="3" fill="${ink}"/><rect x="-6" y="641.500" width="180" height="6" rx="2" fill="#7f6243"/>
<rect x="10" y="596" width="52" height="45" rx="4" fill="${ink}"/><rect x="13" y="599" width="46" height="41" rx="3" fill="#a77f52"/><path d="M13 613h46M36 599v14" stroke="#5d4226" stroke-width="3"/><rect x="72" y="588" width="34" height="53" rx="6" fill="${ink}"/><rect x="75" y="591" width="28" height="49" rx="4" fill="#4c7fc0"/><rect x="75" y="604" width="28" height="16" fill="#eef2ff" opacity=".85"/><path d="M80 594v43" stroke="#fff" stroke-opacity=".4" stroke-width="3"/><rect x="114" y="604" width="42" height="37" rx="5" fill="${ink}"/><rect x="117" y="607" width="36" height="33" rx="4" fill="#c4474a"/><path d="M121 610h28" stroke="#fff" stroke-opacity=".5" stroke-width="2"/>
<rect x="-26" y="545" width="216" height="19" rx="4" fill="${ink}"/><rect x="-23" y="548" width="210" height="12" rx="3" fill="#a87d4e"/><path d="M-20 549.500H184" stroke="#fff" stroke-opacity=".45" stroke-width="2"/>
<rect x="8" y="506" width="88" height="40" rx="6" fill="${ink}"/><rect x="11" y="509" width="82" height="36" rx="5" fill="#c4474a"/><rect x="11" y="521" width="82" height="4" fill="${ink}" opacity=".6"/><path d="M16 511h72" stroke="#fff" stroke-opacity=".6" stroke-width="2.400"/><rect x="45" y="518" width="14" height="10" rx="2" fill="#d5def6"/><path d="M34 507v-9h36v9" fill="none" stroke="${ink}" stroke-width="8"/><path d="M34 507v-9h36v9" fill="none" stroke="#aebbe0" stroke-width="3.500"/>
<path d="M118 546v-13h38v13" fill="${ink}"/><rect x="122" y="536" width="30" height="9" fill="#5b688e"/><path d="M112 533h50v-11h-15l-4 -7h-20v8z" fill="${ink}"/><path d="M116 530h42v-5h-13l-4 -7h-14v8z" fill="#8492ba"/>`
    const vent = `<circle cx="${FAN[0] + 3}" cy="${FAN[1] + 7}" r="66" fill="#000" opacity=".45" filter="url(#haze)"/><rect x="${FAN[0] - 64}" y="${FAN[1] - 64}" width="128" height="128" rx="16" fill="${ink}"/><rect x="${FAN[0] - 60}" y="${FAN[1] - 60}" width="120" height="120" rx="13" fill="url(#steel)"/><path d="M${FAN[0] - 48} ${FAN[1] - 57.500}h96" stroke="#fff" stroke-opacity=".5" stroke-width="2" stroke-linecap="round"/>${[[-49, -49], [49, -49], [-49, 49], [49, 49]].map(([a, b]) => `<circle cx="${FAN[0] + a}" cy="${FAN[1] + b}" r="5" fill="#121728"/><circle cx="${FAN[0] + a - 0.8}" cy="${FAN[1] + b - 1}" r="3.500" fill="#b7c3e6"/>`).join('')}<circle cx="${FAN[0]}" cy="${FAN[1]}" r="52" fill="${ink}"/><circle cx="${FAN[0]}" cy="${FAN[1]}" r="48" fill="#141a2d"/><circle cx="${FAN[0]}" cy="${FAN[1]}" r="48" fill="url(#deep)"/>`
    const pipe = (x) => `<path d="M${x} -500V694" stroke="${ink}" stroke-width="29"/><path d="M${x} -500V694" stroke="#4b5880" stroke-width="22"/><path d="M${x + 6} -500V694" stroke="#2a3350" stroke-width="9"/><path d="M${x - 6} -500V694" stroke="#aab7dc" stroke-opacity=".6" stroke-width="4"/>${[250, 460, 640].map((y) => `<rect x="${x - 19}" y="${y}" width="38" height="17" rx="5" fill="${ink}"/><rect x="${x - 16}" y="${y + 2}" width="32" height="12" rx="4" fill="#6a779d"/><path d="M${x - 13} ${y + 4}h26" stroke="#fff" stroke-opacity=".5" stroke-width="2"/>`).join('')}`
    const valve = (x, y) => `<circle cx="${x}" cy="${y}" r="23" fill="none" stroke="${ink}" stroke-width="13"/><path d="M${x - 20} ${y}h40M${x} ${y - 20}v40" stroke="${ink}" stroke-width="10"/><circle cx="${x}" cy="${y}" r="23" fill="none" stroke="#c4474a" stroke-width="7"/><path d="M${x - 20} ${y}h40M${x} ${y - 20}v40" stroke="#c4474a" stroke-width="5"/><circle cx="${x}" cy="${y}" r="7" fill="#d5def6"/><path d="M${x - 18} ${y - 15}A23 23 0 0 1 ${x + 6} ${y - 23}" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="2.400"/>`
    const drum = (x, c) => `${shade(x + 45, 694, 52)}<path d="M${x} 584h90v104q-45 12 -90 0z" fill="${ink}"/><path d="M${x + 3} 586h84v100q-42 10 -84 0z" fill="${c}"/><rect x="${x + 3}" y="586" width="84" height="104" fill="url(#round)"/>${[614, 650].map((y) => `<path d="M${x + 2} ${y}q43 9 86 0" fill="none" stroke="${ink}" stroke-opacity=".8" stroke-width="6"/><path d="M${x + 4} ${y + 4}q41 9 82 0" fill="none" stroke="#fff" stroke-opacity=".3" stroke-width="2"/>`).join('')}<ellipse cx="${x + 45}" cy="584" rx="45" ry="11" fill="${ink}"/><ellipse cx="${x + 45}" cy="583" rx="41" ry="8.500" fill="#4d5a80"/><ellipse cx="${x + 45}" cy="585" rx="35" ry="6" fill="#262e48"/><ellipse cx="${x + 60}" cy="585" rx="6" ry="2.400" fill="#aab7dc"/>`
    const locker = `${shade(-122, 694, 92)}<rect x="-206" y="392" width="166" height="300" rx="8" fill="${ink}"/>${[-202, -121].map((x) => `<rect x="${x}" y="397" width="77" height="290" rx="5" fill="#40669a"/><path d="M${x + 4} 399h69" stroke="#fff" stroke-opacity=".45" stroke-width="2"/>${[0, 1, 2, 3].map((i) => `<rect x="${x + 20}" y="${416 + i * 11}" width="37" height="5" rx="2.500" fill="${ink}" opacity=".75"/>`).join('')}<rect x="${x + 60}" y="522" width="8" height="32" rx="4" fill="#d5def6"/>`).join('')}`
    const rack = `<rect x="1352" y="300" width="14" height="394" fill="${ink}"/><rect x="1355" y="300" width="8" height="392" fill="#6e7ca4"/><rect x="1484" y="300" width="14" height="394" fill="${ink}"/><rect x="1487" y="300" width="8" height="392" fill="#6e7ca4"/>${[424, 558].map((y) => `<rect x="1346" y="${y}" width="160" height="13" rx="3" fill="${ink}"/><rect x="1349" y="${y + 2}" width="154" height="7" rx="2" fill="#8e9bc2"/>`).join('')}${[390, 356].map((y) => tyre(1376, y)).join('')}${[524, 490, 456].map((y) => tyre(1374, y, 104)).join('')}${[660, 626, 592].map((y) => tyre(1376, y)).join('')}`
    return `<defs>
<linearGradient id="top" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#04060e" stop-opacity=".8"/><stop offset=".5" stop-color="#04060e" stop-opacity=".34"/><stop offset=".62" stop-color="#04060e" stop-opacity=".14"/><stop offset=".8" stop-color="#04060e" stop-opacity=".1"/><stop offset="1" stop-color="#04060e" stop-opacity=".46"/></linearGradient>
<linearGradient id="top2" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".1"/><stop offset="1" stop-color="#000" stop-opacity=".34"/></linearGradient>
<linearGradient id="round" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".28"/><stop offset=".26" stop-color="#fff" stop-opacity=".24"/><stop offset=".55" stop-color="#000" stop-opacity=".04"/><stop offset="1" stop-color="#000" stop-opacity=".5"/></linearGradient>
<linearGradient id="floor" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#59627e"/><stop offset=".5" stop-color="#3b435c"/><stop offset="1" stop-color="#20263c"/></linearGradient>
<linearGradient id="steel" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#9ba9d0"/><stop offset=".16" stop-color="#5f6c93"/><stop offset="1" stop-color="#2d3654"/></linearGradient>
<linearGradient id="red" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#d2594f"/><stop offset=".5" stop-color="#a33b3d"/><stop offset="1" stop-color="#6d2530"/></linearGradient>
<linearGradient id="cone" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#ff9a52"/><stop offset=".45" stop-color="#ee6b2d"/><stop offset="1" stop-color="#9c3a1c"/></linearGradient>
<linearGradient id="rubber" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#20263a"/><stop offset=".3" stop-color="#454f6e"/><stop offset="1" stop-color="#141828"/></linearGradient>
<linearGradient id="post" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="#8b99c0"/><stop offset=".45" stop-color="#535f83"/><stop offset="1" stop-color="#262e48"/></linearGradient>
<linearGradient id="board" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#10162a"/><stop offset="1" stop-color="#1e2742"/></linearGradient>
<radialGradient id="deep"><stop offset=".55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".6"/></radialGradient>
<radialGradient id="pool"><stop offset="0" stop-color="#ffe2a8" stop-opacity=".34"/><stop offset=".5" stop-color="#ffd28a" stop-opacity=".12"/><stop offset="1" stop-color="#ffd28a" stop-opacity="0"/></radialGradient>
<filter id="haze" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="7"/></filter>
<mask id="m" maskUnits="userSpaceOnUse" x="-400" y="-500" width="2200" height="2000"><rect x="-400" y="-500" width="2200" height="2000" fill="#fff"/><rect x="320" y="270" width="640" height="420" fill="#000"/></mask></defs>
<g mask="url(#m)"><rect x="-400" y="-500" width="2200" height="2000" fill="#262c42"/>${blocks}${stripe}
<rect x="-400" y="676" width="2200" height="16" fill="${ink}" opacity=".55"/><rect x="-400" y="690" width="2200" height="800" fill="url(#floor)"/>${floor}
${pipe(1304)}${valve(1304, 398)}${locker}${rack}${tools}${vent}
<rect x="-400" y="-500" width="2200" height="1190" fill="url(#top)"/>
${[412, 642, 872].map((x) => `<ellipse cx="${x}" cy="176" rx="190" ry="150" fill="url(#pool)"/>`).join('')}
<rect x="272" y="250" width="736" height="446" rx="14" fill="#000" opacity=".5" filter="url(#haze)"/>
${bench}${shade(240, 694, 58)}${[660, 627, 594].map((y, i) => tyre(191 + [0, 4, -3][i], y)).join('')}${chest}${cone(1056)}${drum(-70 - 330, '#3f8f6d')}
${lamp(222)}${lamp(1058)}${post(288)}${post(960, true)}${sign}
<rect x="256" y="688" width="768" height="24" rx="4" fill="${ink}"/><clipPath id="hz"><rect x="259" y="691" width="762" height="18" rx="3"/></clipPath><g clip-path="url(#hz)"><rect x="259" y="691" width="762" height="18" fill="#23293f"/>${hazard}<path d="M259 692H1021" stroke="#fff" stroke-opacity=".4" stroke-width="2.400"/><rect x="259" y="702" width="762" height="7" fill="#000" opacity=".25"/></g></g>`
  }
  // Round the sign: the bulbs, a row above the board and a row below.
  const BULBS = [...Array.from({ length: 18 }, (_, i) => [310 + i * 38.8, 182.2]), ...Array.from({ length: 18 }, (_, i) => [310 + i * 38.8, 254]), [296.5, 218], [983.5, 218]]
  const FAN = [1184, 372]
  // (Drawn whole, 2002 x 2048, then cut: a blur stops at the edge of what's drawn.)
  let front
  const cut = async (left, top, w, h) => {
    front ??= sharp(await draw(scene(), 0, 0, 2002, 2048, '-240 -420 1759.6 1800')).ensureAlpha().raw().toBuffer()
    const all = await front, data = Buffer.alloc(w * h * 4)
    for (let j = 0; j < h; j++) { const at = ((j + top) * 2002 + left) * 4; all.copy(data, j * w * 4, at, at + w * 4) }
    return data
  }
  const save = (data, h) => sharp(data, { raw: { width: 1024, height: h, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
  const half = (left) => async () => {
    const data = await cut(left, 512, 1024, 1024)
    // (The right half comes in over the left across the strip they share.)
    if (left) for (let j = 0; j < 1024; j++) for (let i = 0; i < 40; i++) data[(j * 1024 + i) * 4 + 3] = Math.round(data[(j * 1024 + i) * 4 + 3] * (i / 40))
    return save(data, 1024)
  }
  // More wall above and more drive below, for a phone held upright: 900 x 450 each, one over the other.
  const tall = async () => save(Buffer.concat([await cut(489, 0, 1024, 512), await cut(489, 1536, 1024, 512)]), 1024)
  // The sign's bulbs lit, every other one: the show turns it round for the rest. White, to be coloured.
  const bulbs = () => draw(`<defs><radialGradient id="b"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset=".4" stop-color="#fff" stop-opacity=".22"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>${BULBS.filter(([x, y], i) => (i < 18 ? i % 2 === 0 : i < 36 ? i % 2 === 0 : i === 36)).map(([x, y]) => `<circle cx="${x}" cy="${y}" r="21" fill="url(#b)"/><circle cx="${x}" cy="${y}" r="5.4" fill="#fff"/>`).join('')}`, 0, 0, 1024, 192, '256 151.1 768 134')
  // The wall fan's blades, to turn, and the guard over them.
  const fan = () => draw(`<g transform="translate(50 50)">${[0, 72, 144, 216, 288].map((a) => `<g transform="rotate(${a})"><path d="M-3 -8C-22 -20 -20 -42 -4 -46C12 -44 14 -24 6 -6Z" fill="#0b0f1c"/><path d="M-2 -9C-17 -20 -16 -39 -4 -43C8 -41 10 -24 4 -8Z" fill="#7f8db5"/><path d="M-13 -30C-12 -37 -8 -41 -4 -42" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="2" stroke-linecap="round"/></g>`).join('')}<circle r="11" fill="#0b0f1c"/><circle r="8" fill="#c4474a"/></g>`, 100, 100, 256, 256)
  const guard = () => draw(`<g transform="translate(60 60)" fill="none">${[16, 30, 44].map((r) => `<circle r="${r}" stroke="#0b0f1c" stroke-width="4.500"/><circle r="${r}" stroke="#a9b6da" stroke-width="2"/>`).join('')}${[0, 45, 90, 135].map((a) => `<path d="M-50 0H50" transform="rotate(${a})" stroke="#0b0f1c" stroke-width="5"/><path d="M-50 0H50" transform="rotate(${a})" stroke="#a9b6da" stroke-width="2.400"/>`).join('')}<circle r="52" stroke="#0b0f1c" stroke-width="7"/><circle r="52" stroke="#8190b8" stroke-width="3"/></g>`, 120, 120, 256, 256)
  // The lamps' cages, over the light in them.
  const cage = () => draw(`${[14, 32, 50, 68].map((y) => `<path d="M2 ${y}h28" stroke="#0b0f1c" stroke-width="4.600"/><path d="M2 ${y - 0.6}h28" stroke="#a9b6da" stroke-width="2"/>`).join('')}<path d="M16 2v80" stroke="#0b0f1c" stroke-width="4.600"/><path d="M15.400 2v80" stroke="#a9b6da" stroke-width="2"/>`, 32, 84, 98, 256)
  // Light coming in shafts through the door's four windows, falling towards you.
  const rays = () => {
    const w = 1024, h = 512, buf = Buffer.alloc(w * h * 4, 255)
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
      const y = (j + 0.5) / h, x = (((i + 0.5) / w) * 2 - 1) * 1.5 // (doorway half-widths)
      let a = 0
      for (const c of [-0.708, -0.236, 0.236, 0.708]) {
        const mid = c * (1 + 0.75 * y), wide = 0.18 * (1 + 0.95 * y), soft = 0.012 + 0.11 * y
        a += 1 / (1 + Math.exp((Math.abs(x - mid) - wide) / soft)) * (0.86 + 0.14 * Math.sin((x - mid) * 60 / (1 + y)))
      }
      buf[(j * w + i) * 4 + 3] = Math.round(255 * Math.min(1, a) * (1 - y) ** 1.35 * Math.min(1, y / 0.02) * 0.62)
    }
    return sharp(buf, { raw: { width: w, height: h, channels: 4 } }).png({ compressionLevel: 9 }).toBuffer()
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
    // Worn warning stripes along the bottom section, and rust run down from the screws.
    if (kind === 3) { let bars = ''; for (let x = -10; x < 660; x += 26) bars += `<path d="M${x} 75l9 -9h12l-9 9z" fill="${grey(0.2)}" opacity=".6"/>`; out.push(bars) }
    for (let i = 0; i < 7; i++) { const x = pick(windows ? [30, 160, 180, 311, 331, 462, 482, 610] : [7, 633, 165, 316, 467, 95, 246, 397, 548]) + between(-3, 3), y = windows ? 66 : between(12, 40), l = between(12, 30); out.push(`<path d="M${f1(x)} ${f1(y)}v${f1(Math.min(l, 80 - y))}" stroke="#000" stroke-opacity="${between(0.07, 0.16).toFixed(2)}" stroke-width="${f1(between(1.5, 4))}" stroke-linecap="round"/>`) }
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

  return { garagewall: half(0), garagetall: tall, garageright: half(978), garagebulbs: bulbs, garagefan: fan, garageguard: guard, garagecage: cage, garagerays: rays, garagepanel: panel, garagetorn: torn, garagedent: dent, garagebits: bits, garagecrack: crack, garageroom: room, garagerails: rails(false), garagewreck: rails(true), garagespill: spill, garagemark: mark }
}
