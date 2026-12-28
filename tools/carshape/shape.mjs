// Writes src/shared/CarShape.luau: every car's outermost points, so a picture of it
// (client/Thumb.pose) can be aimed at the middle of what's really drawn. Roblox only tells a script
// the box round each part, and a car's rounded nose leaves its box's corner empty: aimed by the
// boxes, cars sat up to 30 pixels to one side on the prize cards.
//
// tools/models/build.mjs calls this on every conversion, so a new or redrawn car is measured in the
// same publish that brings it.
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const FILE = join(dirname(fileURLToPath(import.meta.url)), '../../src/shared/CarShape.luau')

// Directions spread evenly over a ball: the farthest point each way is kept.
const DIRS = Array.from({ length: 60 }, (_, i) => {
  const y = 1 - (2 * i + 1) / 60, r = Math.sqrt(1 - y * y), a = i * Math.PI * (3 - Math.sqrt(5))
  return [r * Math.cos(a), y, r * Math.sin(a)]
})
// And the ways that matter most, the edges of the picture as the cards see a car ([degrees round,
// degrees down]: Thumb.pose with middle, then a plain picture's own camera): square to the lines from
// the camera to its left, right, top and bottom edges (tan: how far off the middle that line runs).
const VIEWS = [[31, 12], [31, 14], [31, 20], [41, 26]]
const EDGES = VIEWS.flatMap(([round, down]) => {
  const yaw = (round * Math.PI) / 180, pitch = (down * Math.PI) / 180
  const back = [Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch)]
  const right = [Math.cos(yaw), 0, -Math.sin(yaw)]
  const up = [-Math.sin(yaw) * Math.sin(pitch), Math.cos(pitch), -Math.cos(yaw) * Math.sin(pitch)]
  return [[right, [0.2, 0.3, 0.48]], [up, [0.08, 0.16, 0.22]]].flatMap(([side, tans]) =>
    tans.flatMap((tan) => [1, -1].map((way) => side.map((v, i) => way * v + tan * back[i]))))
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

// The cars that stand in pictures: all but the city's service vehicles and riderless bikes ("svc:", "bike:").
export const pictured = (data) => data.models.filter((m) => m.kind === 'car' && !m.id.includes(':')).map((m) => m.id)

// made: what build.mjs's convert() returned; ids: the cars in it. Cars the file already has that
// aren't in this run (one drawing only a few) keep their lines. Returns how many it wrote.
export function writeCarShapes(made, ids) {
  const lines = new Map()
  if (existsSync(FILE)) for (const l of readFileSync(FILE, 'utf8').split('\n')) {
    const id = /^\t(\w+) = \{/.exec(l)?.[1]
    if (id) lines.set(id, l)
  }
  let wrote = 0
  for (const id of ids) {
    if (!made.models[id]) continue
    const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], all = []
    for (const [k, x, y, z, qx, qy, qz, qw, sx, sy, sz, look, key] of made.models[id]) {
      if ((made.looks[look - 1].transparency ?? 0) >= 0.95) continue
      const place = (p) => turn([qx, qy, qz, qw], [p[0] * sx, p[1] * sy, p[2] * sz]).map((v, i) => v + [x, y, z][i])
      for (const p of UNIT.b.map(place)) for (let i = 0; i < 3; i++) (lo[i] = Math.min(lo[i], p[i])), (hi[i] = Math.max(hi[i], p[i]))
      if (k === 'm') {
        const { pos, size } = made.meshes.get(key)
        for (let i = 0; i < pos.length; i += 3) all.push(place([0, 1, 2].map((j) => pos[i + j] / Math.max(size[j], 1e-6))))
      } else all.push(...UNIT[k].map(place))
    }
    const mid = lo.map((v, i) => (v + hi[i]) / 2)
    const far = new Set([...DIRS, ...EDGES].map((d) => {
      let best, most = -Infinity
      for (const p of all) {
        const v = p[0] * d[0] + p[1] * d[1] + p[2] * d[2]
        if (v > most) (most = v), (best = p)
      }
      return best.map((v, i) => +(v - mid[i]).toFixed(2)).join(', ')
    }))
    lines.set(id, `\t${id} = { ${hi.map((v, i) => +(v - lo[i]).toFixed(2)).join(', ')}, ${[...far].join(', ')} },`)
    wrote++
  }
  writeFileSync(FILE, `--!strict
-- Written by tools/carshape/shape.mjs (tools/models/build.mjs runs it): don't edit. Each car's size
-- (x, y, z, in studs, of the box round all its parts), then its outermost points from that box's
-- middle (x, y, z each).
return ({
${[...lines.keys()].sort().map((k) => lines.get(k)).join('\n')}
} :: any) :: { [string]: { number } }
`)
  return wrote
}
