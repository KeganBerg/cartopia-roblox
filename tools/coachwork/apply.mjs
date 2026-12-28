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
      t = t.replace(find, () => to)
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
  // The garage's parts follow them.
  const mods = join(src, 'scene/CarMods.tsx')
  s = readFileSync(mods, 'utf8').replaceAll('withRoom(carFrame(body, model), all)', 'withRoom(seen(body, model), all)')
  if (!s.includes('seen(body, model)')) throw new Error("coachwork: can't find the mods' frame in CarMods.tsx")
  s += `\n${MARK}\nimport { carGeo } from './CarModel'\nimport { coached } from './coach'\nimport { isBike } from '../game/data'\nfunction seen(body: Body, model?: string) {\n  if (!isBike(body)) carGeo(body, {}, model)\n  return coached(carFrame(body, model), model ?? body)\n}\n`
  writeFileSync(mods, s)
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const web = process.argv[2]
  if (!web) throw new Error('usage: node tools/coachwork/apply.mjs <web repo>')
  apply(web)
  console.log(`coachwork: every car's wheels are inside its body in ${web}`)
}
