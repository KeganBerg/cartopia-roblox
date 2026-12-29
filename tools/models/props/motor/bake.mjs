// The Velora Motor Museum's models (cars.mjs, things.mjs), turned into meshes for Roblox.
//
//   node tools/models/props/motor/bake.mjs <folder with node_modules/three>   (ONLY=car1,pip remakes just those)
//
// Writes tools/models/props/motor.json (tools/models/build.mjs adds each mesh as a model
// "motor:<name>:<group>:<n>", uploaded with the others) and src/shared/MotorShapes.luau (where each
// goes in its model, its size and its colour; client/AnimalMeshes draws them). One unit is one stud, the
// ground at y = 0. Everything of one colour in one group is one mesh. A car is drawn facing +x and
// written out facing -z, as Roblox looks; a thing is drawn with its front to +z and written the same way.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { duchess, exhibit, pip } from './cars.mjs'
import { T } from './kit.mjs'
import { DERBY } from './derby.mjs'
import { THINGS } from './things.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../../../..')
const { MeshoptSimplifier } = createRequire(join(ROOT, 'tools/models/package.json'))('meshoptimizer')

const EXHIBITS = 16
const MODELS = {
  ...Object.fromEntries(Array.from({ length: EXHIBITS }, (_, i) => [`car${i + 1}`, () => exhibit(i + 1)])),
  duchess,
  pip,
}
// The Night Parade aura's cars (client/Auras "nightparade"): three of the exhibits as toys 1.8 studs
// long, each in two tones of light, the bodywork and what's dark on it.
const TOY = 0.09
const toy = (n) => {
  const g = exhibit(n)
  const tone = (l) => {
    const v = [1, 3, 5].map((i) => parseInt(l.c.slice(i, i + 2), 16))
    return { c: l.t > 0 || (v[0] + v[1] + v[2] < 130 && l.m !== 'Metal') ? '#808080' : '#ffffff', m: 'Neon', r: 0, t: 0 }
  }
  g.traverse((o) => {
    if (o.isMesh) o.userData.look = tone(o.userData.look)
    if (o.userData.group === 'eyes' || o.userData.group === 'shut') o.visible = false
  })
  const root = new T.Group()
  root.userData.group = 'toy'
  g.scale.setScalar(TOY)
  root.add(g)
  return root
}
MODELS.toy1 = () => toy(5)
MODELS.toy2 = () => toy(9)
MODELS.toy3 = () => toy(1)
const TOYS = new Set(['toy1', 'toy2', 'toy3'])
const cars = new Set(Object.keys(MODELS))
Object.assign(MODELS, THINGS)
// (Scrapyard Bowl's derby cars come the same way: each panel a group of its own.)
Object.assign(MODELS, DERBY)

// How far a simplified surface may stray (studs).
const STRAY = 0.017
const TOY_STRAY = 0.006
// (The dummies are small, and all round limbs.)
const DUMMY_STRAY = 0.006
// (Tyres, their white walls and hubcaps: big rounds, looked at up close.)
const ROUND_STRAY = 0.006
const ROUNDS = new Set(['#17191e', '#f4efe2', '#b4c0ce'])
const r3 = (x) => Math.round(x * 1000) / 1000 || 0
const r2 = (x) => Math.round(x * 100) / 100 || 0

// Everything of one colour in one group of a model, as one list of triangles.
function gather(root, face, whole) {
  root.updateMatrixWorld(true)
  const sets = new Map()
  root.traverse((o) => {
    if (!o.isMesh) return
    let g = o
    while (g && !g.userData.group) g = g.parent
    if (whole && !g.visible) return
    const name = whole ?? g?.userData.group ?? 'body'
    const look = o.userData.look
    const key = [name, look.c, look.m, look.r, look.t].join()
    if (!sets.has(key)) sets.set(key, { name, look, tris: [] })
    const geo = o.geometry.index ? o.geometry : o.geometry.clone()
    const p = geo.attributes.position, n = geo.attributes.normal
    const nm = new T.Matrix3().getNormalMatrix(o.matrixWorld)
    const at = (i) => {
      const v = face(new T.Vector3().fromBufferAttribute(p, i).applyMatrix4(o.matrixWorld))
      const w = face(new T.Vector3().fromBufferAttribute(n, i).applyMatrix3(nm).normalize())
      return [v.x, v.y, v.z, w.x, w.y, w.z]
    }
    const idx = geo.index ? geo.index.array : Array.from({ length: p.count }, (_, i) => i)
    const out = sets.get(key).tris
    for (let i = 0; i < idx.length; i += 3) {
      const t = [at(idx[i]), at(idx[i + 1]), at(idx[i + 2])]
      out.push(t)
      if (look.both) out.push([t[0], t[2], t[1]].map((v) => [v[0], v[1], v[2], -v[3], -v[4], -v[5]]))
    }
  })
  return [...sets.values()]
}

// The triangles with shared corners joined, flat ones dropped, and as few as STRAY allows; its middle
// is its origin.
// (A toy's are joined whichever way they face: it's lit from within, and simplifies without cracks.)
function tidy(tris, toy, stray) {
  const seen = new Map(), pos = [], nrm = [], idx = []
  for (const t of tris) {
    const ids = t.map((v) => {
      const k = v.map((x, i) => (i < 3 ? Math.round(x * 500) : toy ? 0 : Math.round(x * 12))).join()
      if (!seen.has(k)) {
        seen.set(k, pos.length / 3)
        pos.push(v[0], v[1], v[2])
        nrm.push(v[3], v[4], v[5])
      }
      return seen.get(k)
    })
    if (ids[0] !== ids[1] && ids[1] !== ids[2] && ids[0] !== ids[2]) idx.push(...ids)
  }
  const [few] = MeshoptSimplifier.simplify(new Uint32Array(idx), new Float32Array(pos), 3, 0, stray, ['ErrorAbsolute'])
  const kept = new Map(), p = [], n = [], out = []
  for (const i of few) {
    if (!kept.has(i)) {
      kept.set(i, p.length / 3)
      p.push(...pos.slice(i * 3, i * 3 + 3))
      n.push(...nrm.slice(i * 3, i * 3 + 3))
    }
    out.push(kept.get(i))
  }
  const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]
  p.forEach((v, i) => ((lo[i % 3] = Math.min(lo[i % 3], v)), (hi[i % 3] = Math.max(hi[i % 3], v))))
  const mid = lo.map((v, a) => (v + hi[a]) / 2)
  return { at: mid.map(r3), size: lo.map((v, a) => r3(Math.max(0.02, hi[a] - v))), pos: p.map((v, i) => r3(v - mid[i % 3])), nrm: n.map(r2), idx: out }
}

await MeshoptSimplifier.ready
const only = process.env.ONLY?.split(',')
const file = join(HERE, '../motor.json')
const old = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
const list = Object.entries(MODELS).map(([name, make]) => {
  const kept = only && !only.includes(name) && old.find((m) => m.name === name)
  if (kept) return kept
  const face = cars.has(name) ? (v) => v.set(v.z, v.y, -v.x) : (v) => v
  const count = {}
  const meshes = gather(make(), face, TOYS.has(name) ? 'toy' : undefined).map(({ name: group, look, tris }) => {
    count[group] = (count[group] ?? 0) + 1
    return { group, n: count[group], look, ...tidy(tris, TOYS.has(name), TOYS.has(name) ? TOY_STRAY : name.startsWith('dummy') ? DUMMY_STRAY : ROUNDS.has(look.c) || (name === 'bigsix' && look.c === '#d9a441') ? ROUND_STRAY : STRAY) }
  })
  console.log(`${name}: ${meshes.reduce((a, m) => a + m.idx.length / 3, 0)} triangles in ${meshes.length} parts`)
  return { name, meshes }
})
writeFileSync(file, JSON.stringify(list))

const row = (m) => `\t\t{ "${m.group}", ${m.n}, ${[...m.at, ...m.size].join(', ')}, "${m.look.c.slice(1)}", "${m.look.m}", ${m.look.r}, ${m.look.t} },`
writeFileSync(
  join(ROOT, 'src/shared/MotorShapes.luau'),
  `-- GENERATED by tools/models/props/motor/bake.mjs. Don't edit by hand.
-- The Velora Motor Museum's cars and things (shared/MotorMuseum places them; shared/MotorHalls puts
-- them together, client/AnimalMeshes draws them): per model its meshes { group, number, middle x y z, size w h d, colour, material, reflectance,
-- transparency }, in studs, the ground at y = 0, facing -z (a car) or with its front to +z (a thing).
-- Each mesh is the Catalog model "motor:<name>:<group>:<number>".
local MotorShapes: { [string]: { { any } } } = {
${list.map((d) => `\t${d.name} = {\n${d.meshes.map(row).join('\n')}\n\t},`).join('\n')}
}

return MotorShapes
`,
)

// For tools/emulate/render.mjs, which draws them from build/meshes.json by their keys.
const preview = join(ROOT, 'build/meshes.json')
const drawn = existsSync(preview) ? JSON.parse(readFileSync(preview, 'utf8')) : {}
for (const d of list) for (const m of d.meshes) drawn[`motor:${d.name}:${m.group}:${m.n}`] = { pos: m.pos, idx: m.idx, size: m.size, nrm: m.nrm }
mkdirSync(join(ROOT, 'build'), { recursive: true })
writeFileSync(preview, JSON.stringify(drawn))
