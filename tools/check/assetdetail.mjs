// Asset detail check: holds every place tools/check/areadump.luau builds (and Meridian, Highvale
// and the furnished rooms from tools/check/citydump.luau) to the detail of the game's best
// models, so no prop ships as a placeholder shape (Kegan's rule: "new models must match the detail
// level of popular Roblox games and of the existing game models, not simple placeholder shapes").
//
//   bare      a prop that is still one plain box: a crate, chair, seat, bench, table, desk,
//             cabinet... whose every piece is a plain block (no texture, words, glow or mesh) of
//             one material, alone (nothing but the floor touches it) or stacked with more of the
//             same. A real crate has battens and braces, a chair a back and legs, a table legs.
//   detail    each place's objects (pieces that touch, the floors, walls, roads and ground left
//             out), how many pieces an object has on average, how many materials and colours the
//             place uses. These may not fall more than 20% below
//             tools/check/assetdetail-baseline.json, so a rebuild can't quietly flatten a place
//             (20%: the season's snow caps, leaves and flowers come and go with the build).
//
// "bare" may not rise above the baseline (it is 0 everywhere: keep it there).
//
//   node tools/check/assetdetail.mjs [area ...]      (reads build/areas/*.json: run
//                                                    tools/check/assetfit.mjs first, which dumps them)
//   LIST=1 lists every bare prop and where it is; UPDATE=1 writes the baseline.

import fs from 'node:fs'
import { join } from 'node:path'
import { AREAS, FROM_CITY, cityParts, DIR, AIRY, boxOf, near, grid, label, meshy } from './assetfit.mjs'

const BASE = join(import.meta.dirname, 'assetdetail-baseline.json')
const TOUCH = 0.05
// Structure: what an object stands on or in, not part of it (left out before grouping).
const STRUCT = /^(Ground|Floor|Road|Wall|Terrain|Pavement|Lawn|Meadow|Sidewalk|Deck|Slab|Base|Path|Plaza|Kerb|Curb|Ceiling|Roof|Rock|Cliff|Hill|Water|Ice|Snow|Grass|Paving|Platform|Stage)/i
const BIG = 300 // square studs: a piece with a bigger face than this is structure too
// Furnishings that must never be a single plain box.
const PROPS = /(^|[a-z])(Crate|Barrel|Chair|Seat|Stool|Bench|Table|Desk|Locker|Cabinet|Chest|Sofa|Couch|Bed|Shelf|Bin|Trolley|Cart|Kiosk|Booth|Fridge|Oven|Generator|Machine)s?$/
const base = (p) => (p.name || '').split('.').pop().replace(/[#_ -]?[0-9.]+$/, '')
const plain = (p) => !p.texture && !p.text && !p.decal && p.material !== 'Neon' && (p.transparency || 0) < 0.3 && !AIRY.test(p.name || '') && (p.shape === 'Block' || p.shape === 'Wedge')

export function objects(parts) {
  const boxes = parts.map(boxOf)
  const keep = boxes.filter((B) => {
    const p = parts[B.i]
    const s = [...p.size].sort((x, y) => y - x)
    return s[0] * s[1] <= BIG && !STRUCT.test(base(p)) && !meshy(p)
  })
  const G = grid(keep, 24)
  const parent = new Map(keep.map((B) => [B.i, B.i]))
  const find = (i) => { while (parent.get(i) !== i) { parent.set(i, parent.get(parent.get(i))); i = parent.get(i) } return i }
  for (const B of keep) {
    for (const C of G.around(B, TOUCH)) {
      if (!parent.has(C.i) || C.i < B.i || find(B.i) === find(C.i)) continue
      if (near(B, C, TOUCH)) parent.set(find(B.i), find(C.i))
    }
  }
  const comp = new Map()
  for (const B of keep) {
    const r = find(B.i)
    if (!comp.has(r)) comp.set(r, [])
    comp.get(r).push(parts[B.i])
  }
  return [...comp.values()]
}

export function bare(objs) {
  return objs.filter((c) => {
    if (!c.every((p) => plain(p) && PROPS.test(base(p)))) return false
    if (new Set(c.map((p) => p.material + p.shape)).size !== 1) return false
    if (c.length > 1 && (new Set(c.map(base)).size !== 1 || !/Crate|Barrel/.test(base(c[0])))) return false
    return Math.max(...c.flatMap((p) => p.size)) >= 1.5
  })
}

function run() {
  const wanted = process.argv.slice(2).length ? process.argv.slice(2) : AREAS
  const baseline = fs.existsSync(BASE) ? JSON.parse(fs.readFileSync(BASE, 'utf8')) : {}
  const report = {}
  let failed = false
  for (const a of wanted) {
    const parts = FROM_CITY.has(a) ? cityParts(a) : JSON.parse(fs.readFileSync(join(DIR, a + '.json'), 'utf8')).parts
    const objs = objects(parts)
    const found = bare(objs)
    const pieces = objs.reduce((n, c) => n + c.length, 0)
    const r = {
      bare: found.length,
      perObject: +(pieces / Math.max(1, objs.length)).toFixed(2),
      materials: new Set(parts.map((p) => p.material)).size,
      colours: new Set(parts.map((p) => String(p.color).toUpperCase())).size,
    }
    report[a] = r
    const was = baseline[a] || {}
    const notes = []
    // (A place with no baseline yet, such as one just added to AREAS, may have no bare props at all.)
    const allowed = was.bare ?? 0
    if (r.bare > allowed) { failed = true; notes.push(`bare ${r.bare} > ${allowed}`) }
    for (const k of ['perObject', 'materials', 'colours']) {
      if (was[k] != null && r[k] < was[k] * 0.8) { failed = true; notes.push(`${k} ${r[k]} < 80% of ${was[k]}`) }
    }
    console.log(`${a.padEnd(10)} ${String(objs.length).padStart(6)} objects, ${r.perObject} pieces each, ${r.materials} materials, ${r.colours} colours, bare ${r.bare}${notes.length ? '   FAIL: ' + notes.join('; ') : ''}`)
    const groups = new Map()
    for (const c of found) {
      const k = [...new Set(c.map(label))].join(' + ')
      groups.set(k, (groups.get(k) || 0) + 1)
    }
    if (groups.size) console.log('   bare: ' + [...groups].sort((p, q) => q[1] - p[1]).map(([w, n]) => `${n}x ${w}`).join(' | '))
    if (process.env.LIST) for (const c of found) console.log('     ', c.map((p) => `${p.name} ${p.size.map((v) => +v.toFixed(2)).join('x')} ${p.material}`).join(' + '), 'at', c[0].cf.slice(0, 3).map((v) => +v.toFixed(1)).join(','))
  }
  if (process.env.UPDATE) {
    for (const a of wanted) baseline[a] = report[a]
    fs.writeFileSync(BASE, JSON.stringify(baseline, null, 2) + '\n')
    console.log('baseline written')
  } else if (failed) {
    console.log('\nA place has bare placeholder props or lost detail against tools/check/assetdetail-baseline.json.')
    console.log('Give each bare prop its real shape (LIST=1 lists them), or if detail went up, run with UPDATE=1.')
    process.exit(1)
  }
}
run()
