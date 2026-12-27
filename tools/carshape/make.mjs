// Writes src/shared/CarShape.luau: each prize car's outermost points, so a picture of it
// (client/Thumb.pose) can be aimed at the middle of what's really drawn. Roblox only tells a script
// the box round each part, and a car's rounded nose leaves its box's corner empty: aimed by the
// boxes, cars sat up to 30 pixels to one side on the prize cards.
//
//   node tools/carshape/make.mjs <export.json> [export.json...]
//
// The exports come from tools/models/export.test.tsx (RBX_ONLY=cars RBX_CARS=<ids>). A car that has
// been redrawn since no longer matches its size here and is aimed by its boxes, until this runs again.
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { MeshoptSimplifier } from '../models/node_modules/meshoptimizer/index.js'
import { convert, loadModels } from '../models/build.mjs'

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '../..')
await MeshoptSimplifier.ready

// Directions spread evenly over a ball: the farthest point each way is kept.
const DIRS = Array.from({ length: 60 }, (_, i) => {
  const y = 1 - (2 * i + 1) / 60, r = Math.sqrt(1 - y * y), a = i * Math.PI * (3 - Math.sqrt(5))
  return [r * Math.cos(a), y, r * Math.sin(a)]
})
const turn = ([x, y, z, w], [a, b, c]) => {
  const tx = 2 * (y * c - z * b), ty = 2 * (z * a - x * c), tz = 2 * (x * b - y * a)
  return [a + w * tx + y * tz - z * ty, b + w * ty + z * tx - x * tz, c + w * tz + x * ty - y * tx]
}
const span = (n) => Array.from({ length: n }, (_, i) => (i / n) * 2 * Math.PI)
const UNIT = {
  b: [-0.5, 0.5].flatMap((x) => [-0.5, 0.5].flatMap((y) => [-0.5, 0.5].map((z) => [x, y, z]))),
  c: [-0.5, 0.5].flatMap((x) => span(24).map((a) => [x, Math.cos(a) / 2, Math.sin(a) / 2])),
  s: DIRS.map((d) => d.map((v) => v / 2)),
}
UNIT.e = UNIT.s

const lines = new Map()
for (const file of process.argv.slice(2)) {
  const data = loadModels(file), made = convert(data)
  for (const model of data.models) {
    if (model.kind !== 'car' || !made.models[model.id]) continue
    const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], all = []
    for (const [k, x, y, z, qx, qy, qz, qw, sx, sy, sz, look, key] of made.models[model.id]) {
      if ((made.looks[look - 1].transparency ?? 0) >= 0.95) continue
      const place = (p) => turn([qx, qy, qz, qw], [p[0] * sx, p[1] * sy, p[2] * sz]).map((v, i) => v + [x, y, z][i])
      for (const p of UNIT.b.map(place)) for (let i = 0; i < 3; i++) (lo[i] = Math.min(lo[i], p[i])), (hi[i] = Math.max(hi[i], p[i]))
      if (k === 'm') {
        const { pos, size } = made.meshes.get(key)
        for (let i = 0; i < pos.length; i += 3) all.push(place([0, 1, 2].map((j) => pos[i + j] / Math.max(size[j], 1e-6))))
      } else all.push(...UNIT[k].map(place))
    }
    const mid = lo.map((v, i) => (v + hi[i]) / 2)
    const far = new Set(DIRS.map((d) => {
      let best, most = -Infinity
      for (const p of all) {
        const v = p[0] * d[0] + p[1] * d[1] + p[2] * d[2]
        if (v > most) (most = v), (best = p)
      }
      return best.map((v, i) => +(v - mid[i]).toFixed(2)).join(', ')
    }))
    lines.set(model.id, `\t${model.id} = { ${hi.map((v, i) => +(v - lo[i]).toFixed(2)).join(', ')}, ${[...far].join(', ')} },`)
  }
}
writeFileSync(join(ROOT, 'src/shared/CarShape.luau'), `--!strict
-- Written by tools/carshape/make.mjs: don't edit. Each prize car's size (x, y, z, in studs, of the box
-- round all its parts), then its outermost points from that box's middle (x, y, z each).
return ({
${[...lines.keys()].sort().map((k) => lines.get(k)).join('\n')}
} :: any) :: { [string]: { number } }
`)
console.log(`${lines.size} cars`)
