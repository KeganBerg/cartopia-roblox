// Fails if a sculpted model (tools/models/props: the dogs, the animals, the Catacombs' bones, the desert's nuggets, the
// townspeople) has holes: triangles turned over against their neighbours (Roblox draws only a
// triangle's front), or a gap between two colours' meshes. In Studio those were specks of grass seen through a poodle.
//
//   node tools/check/meshholes.mjs

import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const PROPS = join(dirname(fileURLToPath(import.meta.url)), '../models/props')
const GAP = 0.004 // studs between two edges that should meet
const OVER = 10 // edges both of whose triangles run the same way (a few are two shapes touching)

// How far p is from the line a to b.
function away(p, a, b) {
  const d = b.map((v, i) => v - a[i]), l = d[0] ** 2 + d[1] ** 2 + d[2] ** 2
  const t = l ? Math.max(0, Math.min(1, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1] + (p[2] - a[2]) * d[2]) / l)) : 0
  return Math.hypot(...p.map((v, i) => v - a[i] - d[i] * t))
}

// One piece's meshes (a colour each) looked at together: { over, gap }.
export function holes(meshes) {
  const edges = new Map()
  for (const { pos, idx: all, at, tuck } of meshes) {
    // (Not the edges tucked under the next colour: tools/models/props/dogs.mjs, piece.)
    const idx = tuck ? all.slice(0, -tuck * 3) : all
    const corner = (v) => [0, 1, 2].map((k) => Math.round((pos[v * 3 + k] + (at?.[k] ?? 0)) * 1000) / 1000).join()
    for (let i = 0; i < idx.length; i += 3) {
      const t = [corner(idx[i]), corner(idx[i + 1]), corner(idx[i + 2])]
      if (new Set(t).size < 3) continue
      for (let k = 0; k < 3; k++) {
        const a = t[k], b = t[(k + 1) % 3], key = a < b ? `${a}|${b}` : `${b}|${a}`
        const e = edges.get(key) ?? [0, 0]
        e[a < b ? 0 : 1]++
        edges.set(key, e)
      }
    }
  }
  const open = [...edges].filter(([, [a, b]]) => a !== b)
  const lines = open.map(([key]) => key.split('|').map((p) => p.split(',').map(Number)))
  let gap = 0
  lines.forEach(([a, b], i) => {
    const mid = a.map((v, k) => (v + b[k]) / 2)
    let near = Infinity
    lines.forEach((l, j) => { if (i !== j) near = Math.min(near, away(mid, ...l)) })
    if (near > gap) gap = near
  })
  return { over: open.filter(([, [a, b]]) => a + b > 1).length, gap }
}

const read = (file) => JSON.parse(readFileSync(join(PROPS, file), 'utf8'))
const pieces = []
for (const d of read('dogs.json')) for (const p of d.pieces) pieces.push([`dog ${d.name} ${p.name}`, Object.values(p.subs)])
for (const a of read('animals.json')) for (const part of new Set(a.meshes.map((m) => m.part))) pieces.push([`${a.name} ${part}`, a.meshes.filter((m) => m.part === part)])
for (const b of read('bones.json')) pieces.push([`bones ${b.name}`, Object.values(b.subs)])
for (const n of read('nuggets.json')) pieces.push([`nugget ${n.name}`, Object.values(n.subs)])
for (const m of read('markers.json')) pieces.push([`marker ${m.name}`, Object.values(m.subs)])
for (const p of read('avatar.json')) pieces.push([`avatar ${p.name}`, Object.values(p.subs)])

let bad = 0
for (const [name, meshes] of pieces) {
  const { over, gap } = holes(meshes)
  if (over <= OVER && gap <= GAP) continue
  bad++
  console.log(`${name}: ${over} edges turned over, widest gap ${gap.toFixed(3)} studs`)
}
console.log(`mesh holes: ${pieces.length} sculpted pieces, ${bad} with holes`)
if (bad) process.exit(1)
