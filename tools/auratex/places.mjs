// Photographs the real race places for the Race menu's cards (client/RaceMenu K.burst, o.place):
// tools/auratex/art/place_<name>.webp, which build.mjs then hands to the uploader. Run it again
// only when a place changes its look.
//
//   node tools/models/build.mjs <web repo>            (the real meshes; about 20 minutes)
//   rojo build -o build/place.rbxl
//   GRID_CARS=0 lune run tools/emulate/{raceway,hubcircuit,dragway,hub,karts}.luau build/place.rbxl
//   lune run tools/emulate/streetrace.luau build/place.rbxl     (prints its camera)
//   VENUE=<id> lune run tools/emulate/venue.luau build/place.rbxl     (each of the six)
//   node tools/auratex/places.mjs <web repo> [name...]

import { mkdirSync, readFileSync, existsSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { render } from '../emulate/render.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const B = join(ROOT, 'build')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
// (The biggest card is about 300 wide on a laptop, 600 on a big sharp screen; four to eight show at once,
// so each is kept to 1 MB of a phone's memory.)
const W = 640, H = 400

// scene: the dump in build/; cam: its camera file; move: studs to walk forward from there; reach:
// how far (studs) to draw.
const PLACES = {
  raceway: { scene: 'raceway', cam: 'raceway-grid', move: 60, reach: 2600 },
  podium: { scene: 'raceway', cam: 'raceway-podium', reach: 900 },
  grandstand: { scene: 'raceway', cam: 'raceway-crowd', reach: 900 },
  garage: { scene: 'raceway', cam: 'raceway-garage', reach: 500 },
  quick: { scene: 'raceway', cam: 'raceway-weststand', reach: 2600 },
  hubcircuit: { scene: 'hubcircuit', cam: 'hubcircuit-grid', reach: 2600 },
  dragway: { scene: 'dragway', cam: 'dragway-line', reach: 2600 },
  streetrace: { scene: 'streetrace', cam: 'streetrace', move: 75, reach: 2600 },
  stuntpark: { scene: 'hub', cam: 'hub-stunt-loop', reach: 1500 },
  kart_main: { scene: 'kart-main-grid', cam: 'kart-main-grid', reach: 3000 },
  kart_docks: { scene: 'kart-docks-a', cam: 'kart-docks-a', reach: 3000 },
  kart_canyon: { scene: 'kart-canyon-b', cam: 'kart-canyon-b', reach: 3000 },
}
for (const v of ['main', 'snow', 'farm', 'docks', 'beach', 'desert']) PLACES[`venue_${v}`] = { scene: `venue-${v}-card`, cam: `venue-${v}-card`, reach: 9000 }

const SAMPLE = ['KBERGY', 'ANN', 'SPEEDY']

const [web, ...only] = process.argv.slice(2)
mkdirSync(join(HERE, 'art'), { recursive: true })
for (const [name, p] of Object.entries(PLACES)) {
  if (only.length && !only.includes(name)) continue
  const file = join(B, `${p.scene}.json`)
  if (!existsSync(file)) { console.log(`${name}: no ${p.scene}.json yet`); continue }
  const cam = JSON.parse(readFileSync(join(B, `${p.cam}-cam.json`), 'utf8'))
  const scene = JSON.parse(readFileSync(file, 'utf8'))
  // Only what the camera can see: the whole world's meshes are too much for one page.
  const at = cam.from, way = cam.at.map((v, i) => v - at[i]), l = Math.hypot(...way)
  for (let i = 0; i < 3; i++) { at[i] += (way[i] / l) * (p.move ?? 0); cam.at[i] += (way[i] / l) * (p.move ?? 0) }
  scene.parts = scene.parts.filter((q) => {
    // (The podium's and the board's sample names.)
    if (SAMPLE.includes(String(q.text?.text).toUpperCase())) return false
    // (The desert's train waits on the start line until the race runs it.)
    if (name === 'venue_desert' && Math.abs(q.cf[0]) < 9 && q.cf[1] > 1 && q.cf[2] < 45) return false
    const d = [q.cf[0] - at[0], q.cf[1] - at[1], q.cf[2] - at[2]], r = Math.hypot(...q.size) / 2
    const far = Math.hypot(...d)
    return far - r < p.reach && (d[0] * way[0] + d[1] * way[1] + d[2] * way[2]) / l > -r - 10 && (r > far * 0.0012)
  })
  const out = join(B, `place_${name}.png`)
  await render({ web, scene, out, width: W, height: H, camera: { near: 1, ...cam } })
  await sharp(out).resize(W, H).webp({ quality: 90 }).toFile(join(HERE, 'art', `place_${name}.webp`))
  console.log(`${name}: ${scene.parts.length} parts`)
}
