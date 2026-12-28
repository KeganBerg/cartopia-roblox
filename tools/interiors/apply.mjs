// Furnishes every car's cabin (furnish.ts) in a checkout of the web game, so converting it
// (tools/models) brings detailed interiors into the Roblox game. Roblox only: the web game keeps
// its own lighter cabins. Run it on the web checkout before converting (after tools/rollcars and
// tools/servicecars, whose cars it furnishes too):
//
//   node tools/interiors/apply.mjs <web repo>
//
// Safe to run twice: a checkout it has already changed is left as it is. It changes:
//   src/scene/carInterior.ts  furnish.ts, copied
//   src/scene/CarModel.tsx    seat() and steering() draw the detailed seat and wheel, a new
//                             'floor' part (carpet), and each car's Kit is furnished before it's
//                             merged (CABIN: where each car's driver sits, for the exporter)

import { copyFileSync, existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const MARK = '// interiors (Roblox only, tools/interiors/apply.mjs)'

export function apply(web) {
  const src = join(resolve(web), 'src')
  copyFileSync(join(HERE, 'furnish.ts'), join(src, 'scene/carInterior.ts'))
  const file = join(src, 'scene/CarModel.tsx')
  let s = readFileSync(file, 'utf8')
  if (s.includes(MARK)) return
  const swap = (find, to, all = false) => {
    if (!s.includes(find)) throw new Error(`interiors: can't find ${JSON.stringify(find)} in CarModel.tsx`)
    s = all ? s.replaceAll(find, to) : s.replace(find, to)
  }
  swap("import { MODEL_SHAPE } from './carLooks'\n", `import { MODEL_SHAPE } from './carLooks'\n${MARK}\nimport { seat as seatIn, steering as steeringIn, furnish, markCabin, markAxles, CABIN, DRAWN_DRIVER } from './carInterior'\nexport { CABIN }\n`)
  swap('export function seat(k: Kit, x: number, y: number, z: number, w: number, back: number) {\n',
    `export function seat(k: Kit, x: number, y: number, z: number, w: number, back: number) {\n  return seatIn(k, x, y, z, w, back)\n}\n${MARK}: the web's own seat, no longer drawn.\nexport function seatWeb(k: Kit, x: number, y: number, z: number, w: number, back: number) {\n`)
  swap('export function steering(k: Kit, x: number, y: number, z: number) {\n',
    `export function steering(k: Kit, x: number, y: number, z: number) {\n  return steeringIn(k, x, y, z)\n}\n${MARK}: the web's own wheel, no longer drawn.\nexport function steeringWeb(k: Kit, x: number, y: number, z: number) {\n`)
  swap("  | 'pink' | 'mint' | 'cream' | 'waffle'\n", "  | 'pink' | 'mint' | 'cream' | 'waffle'\n  | 'floor' | 'helm'\n")
  swap("  seat: new MeshStandardMaterial({ color: '#3e2723', roughness: 0.7 }),\n", "  seat: new MeshStandardMaterial({ color: '#3e2723', roughness: 0.7 }),\n  floor: new MeshStandardMaterial({ color: '#3a3733', roughness: 0.95 }),\n  helm: new MeshStandardMaterial({ color: '#26282b', roughness: 0.7, metalness: 0.2 }),\n")
  swap("const shared = (['black', 'chrome', 'screen', 'seat', 'wood', 'tail', 'amber', 'dash', 'display', 'pink', 'mint', 'cream', 'waffle'] as const)",
    "const shared = (['black', 'chrome', 'screen', 'seat', 'wood', 'tail', 'amber', 'dash', 'display', 'pink', 'mint', 'cream', 'waffle', 'floor', 'helm'] as const)")
  // Every car's Kit (the lofted ones and the everyday boxy ones) is furnished before it's merged.
  swap('    const out = { parts: k.build(), wheel, zones: [cowl, s.lift + s.body,', '    const out = { parts: furnished(k, model ?? body), wheel, zones: [cowl, s.lift + s.body,')
  swap('  const out = { parts: k.build(), wheel, zones: [cowl, top,', '  const out = { parts: furnished(k, model ?? body), wheel, zones: [cowl, top,')
  swap('function carGeo(body: Body,', `${MARK}\nfunction furnished(k: Kit, id: string) {\n  const cab = furnish(k as never)\n  if (cab && !DRAWN_DRIVER.has(id)) CABIN[id] = cab\n  return k.build()\n}\n\nfunction carGeo(body: Body,`)
  swap('export function brakes(k: Kit, wx: number | ((z: number) => number), wz: number, r: number, w: number, yaw?: (z: number) => number) {\n',
    'export function brakes(k: Kit, wx: number | ((z: number) => number), wz: number, r: number, w: number, yaw?: (z: number) => number) {\n  markAxles(k as never, wz, r)\n')
  // The open cars (roadster, buggy, scout) draw their own bucket seats and wheel: mark them.
  swap("    k.add('black', new TorusGeometry(0.055, 0.012, 5, 14), [-s.wid * 0.2, top + 0.11, s.cabinZ + s.cabinLen * 0.28], [-0.9, 0, 0])\n",
    "    k.add('black', new TorusGeometry(0.055, 0.012, 5, 14), [-s.wid * 0.2, top + 0.11, s.cabinZ + s.cabinLen * 0.28], [-0.9, 0, 0])\n" +
    `    ${MARK}\n    markCabin(k as never, [-1, 1].map((sd) => ({ x: sd * s.wid * 0.2, y: top - 0.004, z: base[2] + 0.01, w: s.wid * 0.25, back: hb })), { x: -s.wid * 0.2, y: top + 0.11, z: s.cabinZ + s.cabinLen * 0.28, tilt: -0.9, rim: 0.055 })\n`)
  writeFileSync(file, s)

  // The hot rod's bench seat (its wheel comes through steering()).
  const hb = join(src, 'scene/packCars/highboy.ts')
  let h = readFileSync(hb, 'utf8')
  if (!h.includes(MARK)) {
    const bench = "  k.add('seat', rbox(0.4, 0.04, 0.14, 0.015), [0, 0.272, seatZ])\n"
    if (!h.includes(bench)) throw new Error("interiors: can't find the bench seat in highboy.ts")
    h = `import { markCabin } from '../carInterior'\n` + h.replace(bench, `${bench}  ${MARK}\n  markCabin(k as never, [-1, 1].map((sd) => ({ x: sd * 0.13, y: 0.247, z: seatZ, w: 0.15, back: 0.11 })), { x: 0.13, y: 0.365, z: -0.03 })\n`)
    writeFileSync(hb, h)
  }

  // Open prize cars (tools/rollcars). The Tidebreaker's cockpit is steered by a ship's wheel of
  // its own; the two old-timers' bodies are far narrower than their fenders.
  const own = (car, imports, find, add) => {
    const f = join(src, `scene/rollCars/${car}.ts`)
    if (!existsSync(f)) return
    const t = readFileSync(f, 'utf8')
    if (t.includes(MARK)) return
    if (!t.includes(find)) throw new Error(`interiors: can't find ${JSON.stringify(find)} in ${car}.ts`)
    writeFileSync(f, `import { ${imports} } from '../carInterior'\n` + t.replace(find, `${find}  ${MARK}\n  ${add}\n`))
  }
  own('tidebreaker', 'markDriver', "  k.add('seat', box(0.4, 0.004, 0.32), [0, 0.19, -0.07])\n",
    'markDriver(k as never, { hip: [0.1, 0.23, -0.065], back: 0.18, wheel: [wx, wy, wzc], tilt: -0.3, rim: 0.05, pedals: [wx, 0.215, 0.09], roof: 0.6 })')
  own('hayloft', 'markBody', '  h.steering(k, 0.1, 0.45, -0.02)\n', 'markBody(k as never, 0.215)')
  own('phantasm', 'markBody', '  h.steering(k, 0.12, 0.4, 0.17)\n', 'markBody(k as never, 0.225)')
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const web = process.argv[2]
  if (!web) throw new Error('usage: node tools/interiors/apply.mjs <web repo>')
  apply(web)
  console.log(`interiors: furnished every car's cabin in ${web}`)
}
