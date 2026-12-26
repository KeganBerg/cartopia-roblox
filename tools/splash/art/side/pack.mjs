// Packs the side-on car renders (render.tsx, shot by shoot.mjs) into one sheet per car for the
// loading screen (src/first/LoadingScreen.luau), so each car is a single upload:
//   top: the car in white paint, without its wheels (the far ones hide behind the near ones)
//   middle: its paint layer (the render's own pixels inside the paint mask; Roblox tints it with
//           ImageColor3, as the web multiplies the player's paint over its car)
//   bottom: its two near wheels, each cut round, side by side (they turn as the car drives)
// Writes tools/splash/art/side/cars/<id>.webp and cars.json (each sheet's boxes and where the
// wheels sit on the car).
//
//   node tools/splash/art/side/pack.mjs <renders dir>

import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const src = resolve(process.argv[2] ?? '/tmp/side')
const OUT = join(HERE, 'cars')
mkdirSync(OUT, { recursive: true })
const GAP = 4

const raw = async (file) => {
  const { data, info } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
  return { data, w: info.width, h: info.height }
}

// The model draws its race number the same way round on both doors, so on this side it reads
// backwards: turns the number (dark on a cream disc) round inside its disc.
function unmirrorNumber(px, w, h) {
  const cream = (i) => px[i + 3] > 250 && Math.abs(px[i] - 240) < 3 && Math.abs(px[i + 1] - 238) < 3 && Math.abs(px[i + 2] - 216) < 3
  // The disc: the biggest patch of its cream.
  const seen = new Uint8Array(w * h)
  let best = { n: 0 }
  for (let start = 0; start < w * h; start++) {
    if (seen[start] || !cream(start * 4)) continue
    const at = { n: 0, x0: w, x1: 0, y0: h, y1: 0 }
    const todo = [start]
    seen[start] = 1
    while (todo.length) {
      const i = todo.pop(), x = i % w, y = (i - x) / w
      at.n++
      at.x0 = Math.min(at.x0, x); at.x1 = Math.max(at.x1, x); at.y0 = Math.min(at.y0, y); at.y1 = Math.max(at.y1, y)
      for (const j of [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w])
        if (j >= 0 && j < w * h && !seen[j] && cream(j * 4)) { seen[j] = 1; todo.push(j) }
    }
    if (at.n > best.n) best = at
  }
  const { n, x0, x1, y0, y1 } = best
  const D = x1 - x0 + 1
  if (n < 1000 || D < 45 || D > 60) return
  const R = D / 2 - 3, cx = (x0 + x1) / 2, cy = y0 + (D - 1) / 2
  for (let y = y0; y <= y1; y++)
    for (let x = x0; x < cx; x++) {
      if (Math.hypot(x - cx, y - cy) > R) continue
      const a = (y * w + x) * 4, b = (y * w + (x0 + x1 - x)) * 4
      for (let k = 0; k < 4; k++) [px[a + k], px[b + k]] = [px[b + k], px[a + k]]
    }
}

const meta = JSON.parse(readFileSync(join(src, 'meta.json'), 'utf8'))
const out = {}
for (const [id, m] of Object.entries(meta)) {
  const body = await raw(join(src, `${id}-body.png`))
  const mask = await raw(join(src, `${id}-mask.png`))
  const wheels = await raw(join(src, `${id}-wheels.png`))
  const { w, h } = body
  const r = m.radius
  const R = Math.ceil(r) + 1
  // One wheel per axle: straight side on, each far wheel sits exactly behind its near one.
  const near = m.wheels.filter((p, i) => m.wheels.findIndex((q) => Math.abs(q.x - p.x) < 1) === i).sort((a, b) => a.x - b.x)
  const car = body.data
  unmirrorNumber(car, w, h)
  // Paint: the body's pixels where the mask says paint.
  const paint = Buffer.alloc(w * h * 4)
  for (let i = 0; i < w * h * 4; i += 4) {
    paint[i] = body.data[i]
    paint[i + 1] = body.data[i + 1]
    paint[i + 2] = body.data[i + 2]
    paint[i + 3] = Math.round((body.data[i + 3] * mask.data[i + 3]) / 255)
  }
  // Wheels: each near wheel cut round from the wheels-only render.
  const D = 2 * R
  // Wheels in a row under the car, or (a tall car, so the sheet stays within Roblox's 1024
  // pixels) one over the other beside it.
  const beside = 2 * h + 2 * GAP + D > 1024
  const wheelAt = (k) => (beside ? [w + GAP, k * (D + GAP)] : [k * (D + GAP), 2 * h + 2 * GAP])
  const SW = beside ? w + GAP + D : Math.max(w, 2 * D + GAP)
  const SH = beside ? Math.max(2 * h + GAP, 2 * D + GAP) : 2 * h + 2 * GAP + D
  const sheet = Buffer.alloc(SW * SH * 4)
  const put = (buf, bw, bh, ox, oy) => {
    for (let y = 0; y < bh; y++) buf.copy(sheet, ((oy + y) * SW + ox) * 4, y * bw * 4, (y + 1) * bw * 4)
  }
  put(car, w, h, 0, 0)
  put(paint, w, h, 0, h + GAP)
  near.forEach((p, k) => {
    const [ox, wy] = wheelAt(k)
    const cx = Math.round(p.x), cy = Math.round(p.y)
    for (let y = 0; y < D; y++)
      for (let x = 0; x < D; x++) {
        const sx = cx - R + x, sy = cy - R + y
        if (sx < 0 || sy < 0 || sx >= w || sy >= h) continue
        const d = Math.hypot(x + 0.5 - R, y + 0.5 - R)
        // A soft edge a pixel wide, so the turning wheel never shows a jagged rim.
        const edge = Math.max(0, Math.min(1, r + 0.5 - d))
        const si = (sy * w + sx) * 4, di = ((wy + y) * SW + ox + x) * 4
        sheet[di] = wheels.data[si]
        sheet[di + 1] = wheels.data[si + 1]
        sheet[di + 2] = wheels.data[si + 2]
        sheet[di + 3] = Math.round(wheels.data[si + 3] * edge)
      }
  })
  await sharp(sheet, { raw: { width: SW, height: SH, channels: 4 } }).webp({ lossless: true }).toFile(join(OUT, `${id}.webp`))
  out[id] = {
    sheet: [SW, SH],
    car: [0, 0, w, h],
    paint: [0, h + GAP, w, h],
    wheels: near.map((p, k) => ({ rect: [...wheelAt(k), D, D], x: +p.x.toFixed(1), y: +p.y.toFixed(1) })),
    r: +r.toFixed(1),
  }
  console.log(id, SW, SH)
}
writeFileSync(join(HERE, 'cars.json'), JSON.stringify(out, null, 1) + '\n')
