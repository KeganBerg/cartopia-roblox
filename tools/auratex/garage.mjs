// The garage the Lucky Roll's new best comes out of (client/Popups/RollShow): the wall and its
// doorway at night, the steel sections of the door, what flies when it goes, and the room behind.
// They're photographs of a 3D scene (garage/render.py, cut up by garage/finish.py; Kegan, 2026-12-28:
// "redesign garage door graphic style"), kept in garage/*.webp. The light over them is drawn here.
// The wall and the room are to RollShow's own units: the doorway is 640 x 420, in the middle.
// The door, the dents, the scraps and the cracks are greys, for the show to colour.

import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const ART = join(dirname(fileURLToPath(import.meta.url)), 'garage')

export function garage({ sharp }) {
  let s = 97
  const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
  const between = (a, b) => a + rnd() * (b - a)
  const f1 = (v) => v.toFixed(1)
  const draw = (body, vw, vh, w, h, box = `0 0 ${vw} ${vh}`) => sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${box}">${body}</svg>`), { density: 72 }).resize(w, h, { fit: 'fill' }).png({ compressionLevel: 9 }).toBuffer()
  const shot = (name) => () => sharp(join(ART, `${name}.webp`)).png({ compressionLevel: 9 }).toBuffer()

  // Round the sign: the bulbs, a row above the board and a row below.
  const BULBS = [...Array.from({ length: 18 }, (_, i) => [310 + i * 38.8, 182.2]), ...Array.from({ length: 18 }, (_, i) => [310 + i * 38.8, 254]), [296.5, 218], [983.5, 218]]
  // The sign's bulbs lit, every other one: the show turns it round for the rest. White, to be coloured.
  const bulbs = () => draw(`<defs><radialGradient id="b"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset=".4" stop-color="#fff" stop-opacity=".22"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>${BULBS.filter(([x, y], i) => (i < 18 ? i % 2 === 0 : i < 36 ? i % 2 === 0 : i === 36)).map(([x, y]) => `<circle cx="${x}" cy="${y}" r="21" fill="url(#b)"/><circle cx="${x}" cy="${y}" r="5.4" fill="#fff"/>`).join('')}`, 0, 0, 1024, 192, '256 151.1 768 134')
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
    return draw(`<defs><filter id="g" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="9"/></filter></defs>${g('filter="url(#g)" opacity=".7"')}${g('').replace('stroke="#fff"', 'stroke="#04060b" opacity=".6"').replace(/stroke-width="([\d.]+)"/g, (_, w) => `stroke-width="${f1(+w * 2 + 3)}"`)}${g('')}`, 512, 512, 512, 512)
  }

  return {
    garagewall: shot('wall'), garagetall: shot('tall'), garageright: shot('right'), garagefan: shot('fan'), garageguard: shot('guard'), garagecage: shot('cage'),
    garagepanel: shot('panel'), garagetorn: shot('torn'), garagedent: shot('dent'), garagebits: shot('bits'), garageroom: shot('room'), garagerails: shot('rails'), garagewreck: shot('wreck'),
    garagebulbs: bulbs, garagerays: rays, garagecrack: crack, garagespill: spill, garagemark: mark,
  }
}
