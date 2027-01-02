// Puts every car's wheels inside its body, and gives the everyday cars real bodies, in a checkout of
// the web game before it is converted (Roblox only; the web game keeps its own cars). Run it last of
// the tools that change cars (rollcars, workshop, servicecars, interiors, kitfit):
//
//   node tools/coachwork/apply.mjs <web repo>
//
// Safe to run twice.
import { copyFileSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// coachwork (Roblox only, tools/coachwork/apply.mjs)'

const EVERYDAY = {
  truck: 'trail', sedan: 'civic', luxury: 'salon', sports: 'vette', wagon: 'woodie', classic: 'cruiser', muscle: 'stallion',
  coupe: 'gtr', van: 'camper', widebody: 'hellcat', formula: 'monoposto', prototype: 'raiden', compact: 'pip', suv: 'ridgeback',
  hatch: 'hotshot', ev: 'current', super: 'zenith', wedge: 'lambo', roadster: 'miata', rally: 'rally', offroad: 'buggy', rearengine: 'bergmeister',
}

export function apply(web) {
  const src = join(resolve(web), 'src')
  for (const f of readdirSync(join(HERE, 'geo'))) copyFileSync(join(HERE, 'geo', f), join(src, 'scene', f))
  const file = join(src, 'scene/CarModel.tsx')
  let s = readFileSync(file, 'utf8')
  if (s.includes(MARK)) return
  const swap = (find, to, all = false) => {
    if (!s.includes(find)) throw new Error(`coachwork: can't find ${JSON.stringify(find)} in CarModel.tsx`)
    s = all ? s.replaceAll(find, to) : s.replace(find, to)
  }
  swap("import { MODEL_SHAPE } from './carLooks'\n", `import { MODEL_SHAPE } from './carLooks'\n${MARK}\nimport { COACH } from './coach'\nimport { coachCar } from './coachCars'\nimport { extras } from './extras'\n`)
  swap('  brakes(k, tx, wz, s.wheel, 0.16)\n', "  extras(k, 'monoposto')\n  brakes(k, tx, wz, s.wheel, 0.16)\n")
  // Before a car's cabin is furnished: its wheels go into its body, and the brakes with them.
  swap('function furnished(k: Kit, id: string) {\n', `function furnished(k: Kit, id: string, s?: Shape) {\n  if (s && !s.tracks) {\n    const c = coachCar(k as never, id, { wz: s.len * 0.33, r: s.wheel, tyre: s.tyre ?? (s.track ? 0.16 : 0.14) }) ${MARK}\n    if (c) for (const n of [0, 1]) brakesAt(k, c.track[n], c.wz[n], c.r, c.tyre)\n  }\n`)
  swap('furnished(k, model ?? body)', 'furnished(k, model ?? body, s)', true)
  swap('// Stock parts that a fitted mod replaces are left out of the merged body.\n', `${MARK}: the brakes of one axle.\nfunction brakesAt(k: Kit, x: number, z: number, r: number, w: number) {\n  for (const sd of [-1, 1]) {\n    const b = brakeGeo(r, w, sd)\n    k.add('dash', b.rotor, [sd * x, r, z])\n    k.add('caliper', b.caliper, [sd * x, r, z])\n  }\n}\n\n// Stock parts that a fitted mod replaces are left out of the merged body.\n`)
  // (As it stands without mods first: that's where its wheels go.)
  swap("  if (body === 'formula') return formulaGeo(key, fit)\n", "  if (body === 'formula') return formulaGeo(key, fit)\n  if (!COACH[model ?? body] && Object.keys(fit).length) carGeo(body, {}, model)\n")
  swap('function carGeo(', 'export function carGeo(')
  // Windows are smoked, as real ones are, not sky blue: the cabin still shows through.
  swap("const seeGlass = new MeshStandardMaterial({ color: '#3d6a8c', metalness: 0.6, roughness: 0.04, transparent: true, opacity: 0.55", "const seeGlass = new MeshStandardMaterial({ color: '#1f2c36', metalness: 0.6, roughness: 0.04, transparent: true, opacity: 0.66")
  swap("glass: new MeshStandardMaterial({ color: '#4f86b0'", "glass: new MeshStandardMaterial({ color: '#2c3d4a'")
  // The cars modelled in Blender stand in for the drawn ones.
  const blended = readdirSync(join(HERE, 'bodies')).map((f) => f.replace('.json', ''))
  for (const id of blended) writeFileSync(join(src, 'scene', `blended_${id}.ts`), `import type { Blended } from './blended'\nexport default JSON.parse(${JSON.stringify(readFileSync(join(HERE, 'bodies', `${id}.json`), 'utf8'))}) as Blended\n`)
  swap('const exotic = (model ? WORKSHOP_GEO[model] : undefined)', 'const exotic = (model ? BLENDED[model] ?? WORKSHOP_GEO[model] : undefined)')
  s += `\n${MARK}\nimport { blendedGeo } from './blended'\n${blended.map((id) => `import blended_${id} from './blended_${id}'\n`).join('')}const BLENDED: Record<string, ReturnType<typeof blendedGeo>> = { ${blended.map((id) => `${id}: blendedGeo('${id}', blended_${id})`).join(', ')} }\n`
  // Roof racks, boards and lamps come off for anything standing on the roof (and only then), the way
  // the web's own bodies do it: the shapes are kept by whether they did (roofMod), not by which part.
  swap('    exotic(k, fit, {', "    exotic(k, { ...fit, lights: roofMod ? 'roofbar' : undefined }, {")
  // Its wheels, where they ended up.
  swap('  const wr = s.wheel * tyre\n', `  const own = COACH[model ?? body] ${MARK}\n  const wheel = own?.r ?? s.wheel\n  const wr = wheel * tyre\n`)
  swap('const ww = (s.tyre ?? (s.track ? 0.16 : 0.14)) * tyre', 'const ww = (own?.tyre ?? s.tyre ?? (s.track ? 0.16 : 0.14)) * tyre')
  swap('-(s.wheel * (1 - tyre) + 0.004', '-(wheel * (1 - tyre) + 0.004')
  swap('const rise = drop + wr - s.wheel\n', 'const rise = drop + wr - wheel\n')
  swap('at={[[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]}', 'at={own ? own.wz.flatMap((z, n) => [[-own.track[n], z], [own.track[n], z]]) : [[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]}')
  // Cars drawn by their body alone (showrooms, driveways, Rusty's yard, the tow truck) are the
  // everyday car of that body.
  const open = 'export function CarModel(props: CarProps) {\n'
  swap(open, `${MARK}\nconst EVERYDAY: Partial<Record<Body, string>> = ${JSON.stringify(EVERYDAY)}\n${open}  if (!props.model && EVERYDAY[props.body]) props = { ...props, model: EVERYDAY[props.body] }\n`)
  writeFileSync(file, s)
  // Rusty's tow truck: its light bar and beacons down on the new cab's roof, its crane post down on
  // the bed's floor, and its finds behind the bed's toolbox (client/RescueLot has the same places).
  const on = (name, list) => {
    const f = join(src, 'scene', name)
    let t = readFileSync(f, 'utf8')
    for (const [find, to] of list) {
      if (typeof find === 'string' ? !t.includes(find) : !find.test(t)) throw new Error(`coachwork: can't find ${String(find)} in ${name}`)
      t = t.replace(find, typeof to === 'function' ? to : () => to)
    }
    writeFileSync(f, t)
  }
  on('TownCars.tsx', [['<mesh position={[0, 0.95, -0.15]}>', '<mesh position={[0, 0.755, 0.03]}>']])
  on('RescueScene.tsx', [
    ['position={[lx, 0.99, -0.15]}', 'position={[lx, 0.8, 0.03]}'],
    ['position={[0, (PIVOT_Y + 0.5) / 2, PIVOT_Z]}', 'position={[0, (PIVOT_Y + 0.44) / 2, PIVOT_Z]}'],
    ['args={[0.1, PIVOT_Y - 0.5, 0.1]}', 'args={[0.1, PIVOT_Y - 0.44, 0.1]}'],
    ['<mesh position={[0, 0.62, PIVOT_Z]}>', '<mesh position={[0, 0.52, PIVOT_Z]}>'],
    ['0.66 + Math.floor(n / 4) * 0.2, -0.28 - (Math.floor(n / 2) % 2) * 0.26]', '0.48 + Math.floor(n / 4) * 0.2, -0.41 - (Math.floor(n / 2) % 2) * 0.17]'],
  ])
  // The crushed cars in the scrapyards' stacks, on the crane's magnet and under the crusher.
  const imp = `${MARK}\nimport { crushed } from './crushed'\n`
  // (The whole of a slab's function, for one that draws the real thing.)
  const slab = (name, len, hgt, wid) => [
    new RegExp(`function ${name}\\(\\{ m, at, c, rot = 0 \\}[^\\n]*\\n[\\s\\S]*?\\n\\}\\n`),
    `function ${name}({ m, at, c, rot = 0 }: { m: Mat; at: V3; c: string; rot?: number }) {\n  return (\n    <group position={at} rotation-y={rot}>\n      {Object.entries(crushed(c, ${len}, ${hgt}, ${wid}, Math.round(at[1] * 90 + at[0] * 7))).map(([k, g]) => <mesh key={k} geometry={g} castShadow receiveShadow>{m(k)}</mesh>)}\n    </group>\n  )\n}\n`,
  ]
  on('TrailerJunkyard.tsx', [
    ["import { CarModel } from './CarModel'\n", `import { CarModel } from './CarModel'\n${imp}`],
    slab('Slab', 0.66, 0.135, 0.35),
    ['        <Box m={m} at={[0, 0.1, 0]} s={[0.66, 0.14, 0.32]} c="#8d6e63" />\n        <Box m={m} at={[-0.04, 0.22, 0]} s={[0.36, 0.12, 0.28]} c="#6d8a99" />\n        {[-0.22, 0.22].map((x) => <Cyl key={x} m={m} at={[x, 0.05, 0]} r={0.06} h={0.34} c="#263238" seg={8} rot={[Math.PI / 2, 0, 0]} />)}\n',
      '        {Object.entries(crushed(\'#8d6e63\', 0.7, 0.26, 0.34, 3, 0.45)).map(([k, g]) => <mesh key={k} geometry={g} position-y={0.13} castShadow>{m(k)}</mesh>)}\n'],
  ])
  on('RustysYard.tsx', [["import { CarModel } from './CarModel'\n", `import { CarModel } from './CarModel'\n${imp}`], slab('Crushed', 0.64, 0.135, 0.33)])
  on('RescueYard.tsx', [
    ["import { CarModel } from './CarModel'\n", `import { CarModel } from './CarModel'\n${imp}`],
    ['      <Box p={[0, 0, 0]} s={[1.05, 0.2, 0.5]} c={c} />\n      <Box p={[0.04, 0.01, 0.252]} s={[0.56, 0.07, 0.01]} c="#37474f" />\n      <Box p={[-0.36, -0.02, 0.252]} s={[0.16, 0.1, 0.01]} c="#8d4a24" />\n      <Box p={[0.04, 0.01, -0.252]} s={[0.56, 0.07, 0.01]} c="#37474f" />\n',
      '      {Object.entries(crushed(c, 1.05, 0.21, 0.52, Math.round(p[1] * 60 + p[0] * 40))).map(([k, g]) => <mesh key={k} geometry={g} castShadow><meshStandardMaterial color={k} /></mesh>)}\n'],
  ])
  // Lofted bodies run straight between their sections: the web's curve swung past them wherever two
  // stood close together, which put waves in long roofs and window lines (Kegan, 2026-12-29).
  on('loft.ts', [
    ['    const pts = b.pts.map((p, j): Pt => [cr(a.pts[j][0], p[0], c.pts[j][0], d.pts[j][0], f), cr(a.pts[j][1], p[1], c.pts[j][1], d.pts[j][1], f), p[2]])\n',
      '    const h = [Math.abs(b.z - a.z), Math.abs(c.z - b.z), Math.abs(d.z - c.z)]\n    const pts = b.pts.map((p, j): Pt => [even(a.pts[j][0], p[0], c.pts[j][0], d.pts[j][0], h, f), even(a.pts[j][1], p[1], c.pts[j][1], d.pts[j][1], h, f), p[2]])\n'],
    ['// Catmull-Rom between key sections', `${MARK}: a curve that never goes past the sections it runs through.
const even = (a: number, b: number, c: number, d: number, h: number[], t: number) => {
  if (h[1] < 1e-6) return b + (c - b) * t
  const s1 = (c - b) / h[1], s0 = h[0] < 1e-6 ? s1 : (b - a) / h[0], s2 = h[2] < 1e-6 ? s1 : (d - c) / h[2]
  const lean = (p: number, q: number, hp: number, hq: number) => (p * q <= 0 ? 0 : (3 * (hp + hq)) / ((2 * hq + hp) / p + (hq + 2 * hp) / q))
  const m0 = lean(s0, s1, h[0] || h[1], h[1]) * h[1], m1 = lean(s1, s2, h[1], h[2] || h[1]) * h[1]
  const t2 = t * t, t3 = t2 * t
  return b * (2 * t3 - 3 * t2 + 1) + m0 * (t3 - 2 * t2 + t) + c * (3 * t2 - 2 * t3) + m1 * (t3 - t2)
}

// Catmull-Rom between key sections`],
    [/const cr = \(a: number[^\n]*\n[^\n]*\n/, ''],
    // Bodies drawn with the exotics' rings stand better (geo/stance.ts).
    ["import { BufferGeometry, Float32BufferAttribute, Vector3 } from 'three'\n", `import { BufferGeometry, Float32BufferAttribute, Vector3 } from 'three'\n${MARK}\nimport { stance } from './stance'\n`],
    ['    this.steps = steps\n', '    this.steps = steps\n    this.keys = stance(keys, (z) => this.near(z))\n'],
  ])
  on('exoticCars.ts', [
    ["import { Loft, type Pt, type Section } from './loft'\n", `import { Loft, type Pt, type Section } from './loft'\n${MARK}\nimport { ringed } from './stance'\n`],
    [/(\[W - 0\.05, yd, !soft\][^\n]*\n  \]\n  )return \{ z, pts \}/, (m, a) => m.replace('return { z, pts }', 'return ringed({ z, pts })')],
  ])
  // The Pontone's number sits clear above its side pipes (they covered the 8's lower half).
  on('restoCars.ts', [
    ['roundel(S, sd, -0.04, 0.138, 0.046)', 'roundel(S, sd, -0.04, 0.151, 0.037)'],
    [/\[x, 0\.09 \+ dy, 0\.26\], \[x, 0\.09 \+ dy, -0\.34\]/, '[x, 0.076 + dy, 0.26], [x, 0.076 + dy, -0.34]'],
    ['[x, 0.09 + dy, -0.355]', '[x, 0.076 + dy, -0.355]'],
  ])
  // The Scatto's tail lamps don't run on round its box flares, which its new arches replace.
  on('packCars/hothatch.ts', [
    [/    k\.add\('tail', plane\(0\.064, 0\.032\), \[sd \* \(out - 0\.036\)[^\n]*\n/, ''],
    [/    if \(!fit\.kit\) k\.add\('tail', plane\(0\.022, 0\.032\), \[sd \* \(out \+ 0\.003\)[^\n]*\n/, ''],
  ])
  // The garage's parts follow them.
  const mods = join(src, 'scene/CarMods.tsx')
  s = readFileSync(mods, 'utf8').replaceAll('withRoom(carFrame(body, model), all)', 'withRoom(seen(body, model), all)')
  // Bodies with their wheels inside them get the wide-arch kits' arches bolted to their flanks.
  for (const [find, to] of [
    ["        const ax = Math.max(f.wx + 0.055, sillX(f) + 0.035)", null],
    ['    else for (const sd of [-1, 1]) {\n      for (const z of [f.wz, -f.wz]) {\n        // Bolt-on arch', "    else for (const own = ownFlares(f, p, false), sides = [-1, 1]; sides.length; ) {\n      const sd = sides.shift()!\n      for (const z of own ? [] : [f.wz, -f.wz]) {\n        // Bolt-on arch"],
    ['    for (const zz of [f.wz, -f.wz]) for (let i = 0; i < n; i++) {\n      // Facet i', '    for (const zz of own ? [] : [f.wz, -f.wz]) for (let i = 0; i < n; i++) {\n      // Facet i'],
    ['  const inner = Math.min(ax - 0.035, f.side - 0.06)\n', '  const inner = Math.min(ax - 0.035, f.side - 0.06)\n  const own = ownFlares(f, p, true)\n'],
    ["    const xi = x - c * 0.35\n", "    const xi = x - c * 0.35\n    const own = f.body !== 'tank' && ownFlares(f, p, true)\n"],
    ['      for (const zz of [f.wz, -f.wz]) {\n        const L = f.wheel * 2.56\n', '      for (const zz of own ? [] : [f.wz, -f.wz]) {\n        const L = f.wheel * 2.56\n'],
    ['all.map((id) => SKIRT[id] ?? 0)), arch, out } }', "all.map((id) => SKIRT[id] ?? 0)), arch: own ? own.reach : arch, out: own ? own.out : out } }"],
    ['  return { ...g, room: { tips', "  const own = all.includes('boxflares') ? ownFlares(g, null, true) : all.includes('widebody') ? ownFlares(g, null, false) : null\n  return { ...g, room: { tips"],
  ]) {
    if (s.split(find).length !== 2) throw new Error(`coachwork: expected one ${JSON.stringify(find)} in CarMods.tsx`)
    if (to) s = s.replace(find, () => to)
  }
  if (!s.includes('seen(body, model)')) throw new Error("coachwork: can't find the mods' frame in CarMods.tsx")
  s += `
${MARK}
import { carGeo, type CarGeo } from './CarModel'
import { coached, flares } from './coach'
import { isBike } from '../game/data'
type Seen = Frame & { coach?: { id: string; parts: CarGeo['parts'] } }
function seen(body: Body, model?: string): Frame {
  if (isBike(body)) return carFrame(body, model)
  const id = model ?? body, parts = carGeo(body, {}, model).parts
  return { ...coached(carFrame(body, model), id, parts), coach: { id, parts } } as Seen
}
// The wide arches made for this body, drawn into p, or null if it has none of its own.
function ownFlares(f: Frame, p: Parts | null, square: boolean) {
  const { coach } = f as Seen
  const own = coach ? flares(coach.id, coach.parts, square) : null
  if (own && p) {
    p.paint.push(own.paint.clone())
    for (const [x, y, z] of own.bolts) p.chrome.push(new CylinderGeometry(0.0065, 0.0065, 0.008, 6).rotateZ(Math.PI / 2).translate(x, y, z))
  }
  return own
}
`
  writeFileSync(mods, s)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const web = process.argv[2]
  if (!web) throw new Error('usage: node tools/coachwork/apply.mjs <web repo>')
  apply(web)
  console.log(`coachwork: every car's wheels are inside its body in ${web}`)
}
