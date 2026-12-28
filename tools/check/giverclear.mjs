// Quest givers in the cities stand clear (Kegan 2026-12-18, "Audit !": a ❗ over a giver poking
// into a shop's sign): nothing of the city (shared/Metro, Downtown, citydump.luau) inside a giver's
// body or the space their ❗ floats in over their head (client/SideQuests signs: 4.2 over the head,
// 4 studs across), and none of the city quests' props (shared/QuestProps) inside the city's things
// (a steamer cart through a lantern post).
//
//   node tools/check/giverclear.mjs        (exit 1 and a list if anything's in the way)
import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { place, Ry, I } from './cityfit.mjs'

const ROOT = join(import.meta.dirname, '../..')
const run = (file, args = []) => execFileSync('luau', [join(ROOT, file), ...args], { cwd: ROOT, maxBuffer: 1 << 30 }).toString()
const DUMP = JSON.parse(run('tools/check/giverdump.luau'))
const city = JSON.parse(run('tools/check/citydump.luau', ['-a', 'summer']))

const parts = []
const add = (cf, p, name) => {
  if (!p.w || !p.h || !p.d || (p.t !== undefined && p.t >= 0.98)) return
  parts.push({ name, size: [p.w, p.h, p.d], p: cf.p, R: cf.R })
}
for (const [src, list, yawed] of [['Velora', city.metro, true], ['Highvale', city.downtown, false]]) {
  for (const sp of list) {
    const frame = { p: [sp.x, sp.y - 0.6, sp.z], R: yawed ? Ry(sp.yaw) : I }
    for (const p of sp.pieces) if (!p.who) add(place(frame, p), p, `${src}.${p.n}`)
  }
}
for (const list of [city.metroFixed, city.edgeFixed, city.streetFixed]) {
  for (const p of list) if (!p.hidden) add(place({ p: [0, 0, 0], R: I }, { u: p.x, y: p.y, v: p.z, ry: p.ry, rx: p.rx }), p, `Fixed.${p.n}`)
}
const inside = (q, x, y, z) => {
  const dx = x - q.p[0], dy = y - q.p[1], dz = z - q.p[2], R = q.R
  const lx = R[0] * dx + R[3] * dy + R[6] * dz, ly = R[1] * dx + R[4] * dy + R[7] * dz, lz = R[2] * dx + R[5] * dy + R[8] * dz
  return Math.abs(lx) <= q.size[0] / 2 && Math.abs(ly) <= q.size[1] / 2 && Math.abs(lz) <= q.size[2] / 2
}
const nearTo = (x, z, r) => parts.filter(q => Math.abs(q.p[0] - x) < r && Math.abs(q.p[2] - z) < r)

const bad = []
// The givers: their body (a thin column to head height) and their ❗'s space over the head.
for (const g of DUMP.givers.filter(g => g.city)) {
  const near = nearTo(g.x, g.z, 60)
  const hits = new Set()
  for (const [zone, r, y0, y1] of [['body', 0.7, 0.4, 5.6], ['❗', 2.0, 7.2, 11.4]]) {
    for (let a = -r; a <= r; a += 0.35) for (let b = -r; b <= r; b += 0.35) {
      if (a * a + b * b > r * r) continue
      for (let y = y0; y <= y1; y += 0.4) for (const q of near) if (inside(q, g.x + a, g.y + y, g.z + b)) hits.add(`${zone} x ${q.name}`)
    }
  }
  for (const h of hits) bad.push(`${g.name} (${g.id}): ${h}`)
}
// The city quests' props: points through each (turned by yaw; quarter-turned pieces swapped).
for (const p of DUMP.props) {
  let [w, h, d] = [p.w, p.h, p.d]
  if (Math.abs(Math.abs(p.rz) - Math.PI / 2) < 0.2) [w, h] = [h, w]
  if (Math.abs(Math.abs(p.rx) - Math.PI / 2) < 0.2) [h, d] = [d, h]
  const near = nearTo(p.x, p.z, 30)
  const c = Math.cos(p.ry), s = Math.sin(p.ry)
  const hits = new Set()
  for (const fa of [-0.35, 0, 0.35]) for (const fb of [-0.35, 0, 0.35]) for (const fc of [-0.35, 0, 0.35]) {
    const lu = fa * w, lv = fc * d
    const x = p.x + lu * c + lv * s, z = p.z - lu * s + lv * c, y = p.y + fb * h
    for (const q of near) if (inside(q, x, y, z)) hits.add(q.name)
  }
  for (const h of hits) bad.push(`${p.g}.${p.n} x ${h}`)
}

if (bad.length) {
  console.log(`giverclear: ${bad.length} in the way\n  ` + [...new Set(bad)].join('\n  '))
  process.exit(1)
}
console.log(`giverclear: ${DUMP.givers.filter(g => g.city).length} city givers and ${DUMP.props.length} props clear`)
