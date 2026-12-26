// Draws the clearcoat metal-flake car paint (Models/Paint.luau "gloss" finish): four tiling
// pictures for a Roblox MaterialVariant (src/materials/CarPaint.model.json, in MaterialService).
//
//   colour     near white, multiplied by the car's colour (part.Color); flakes a touch brighter
//   metalness  0 for the clear lacquer, high on the flakes, so they mirror the sky in the paint's
//              own colour
//   roughness  low everywhere (the glossy clear coat), a little higher on the flakes
//   normal     flat lacquer; each flake tilted its own way, so they catch the sun one by one as
//              the car turns (the sparkle)
//
// Two sets: "full" (laptops, consoles) and "lite" (phones and low settings: fewer, flatter, duller
// flakes, so a small screen shows a soft shimmer, not glitter noise). client/PaintFlake picks one.
//
// Writes build/paintflake/<set>-<map>.png and build/paintflake/list.json for tools/models/upload.mjs
// ("paintflake:<set>-<map>-<hash>"), then src/materials/CarPaint*.model.json with each picture's
// IMAGE id. Roblox only takes image ids in a MaterialVariant (scripts can't set its maps at all),
// and Open Cloud hands back decal ids, so the image ids come from tools/models/images.json or, until
// the key can look them up, tools/paintflake/images.json ({ "<decal id>": <image id> }), filled in
// once from Studio: this writes build/paintflake/lookup.luau, which prints that JSON when run in
// Studio's command bar (or through the Studio MCP). Until every map of a set has an image id the
// variant stays unfinished (attribute Ready false) and cars keep the plain gloss.
//
//   node tools/paintflake/build.mjs            pictures + variants
//   node tools/paintflake/build.mjs --preview  also build/paintflake/preview.png (tools/paintflake/preview.mjs)

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const OUT = join(ROOT, 'build/paintflake')
const MATERIALS = join(ROOT, 'src/materials')
mkdirSync(OUT, { recursive: true })
mkdirSync(MATERIALS, { recursive: true })

const SIZE = 512
// Studs one picture covers on the car. A car is ~10 studs long, so flakes come out a few pixels
// across on a laptop screen from the usual camera, finer than that further away (mipmaps fade them
// into an even metallic sheen, so far cars need no switch).
const STUDS_PER_TILE = 6

const SETS = {
  full: { cell: 4, chance: 0.7, r0: 0.8, r1: 1.7, tilt: 0.42, metal: [0.4, 0.6], baseMetal: 0.12, base: 0.95, flakeCol: 1.0, rough: 0.14, flakeRough: 0.12 },
  lite: { cell: 5, chance: 0.5, r0: 0.8, r1: 1.5, tilt: 0.3, metal: [0.3, 0.45], baseMetal: 0.1, base: 0.96, flakeCol: 1.0, rough: 0.15, flakeRough: 0.14 },
}

// A small seeded random (mulberry32), so the pictures (and their upload hashes) never change by
// themselves.
const rng = (seed) => () => {
  seed |= 0
  seed = (seed + 0x6d2b79f5) | 0
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296
}

// One set's four maps as float arrays. Flakes are small six-sided platelets at random spots
// (jittered on a grid so they spread evenly), each turned and tilted its own way; later ones lie
// over earlier ones, as real flakes do. Edges are 4x4 supersampled, and every distance wraps, so
// the picture tiles with no seam.
function draw(set, seed) {
  const r = rng(seed)
  const n = SIZE * SIZE
  const flakes = []
  const cells = Math.floor(SIZE / set.cell)
  const step = SIZE / cells
  for (let cy = 0; cy < cells; cy++) {
    for (let cx = 0; cx < cells; cx++) {
      if (r() > set.chance) continue
      const tilt = set.tilt * Math.sqrt(r())
      const az = r() * Math.PI * 2
      flakes.push({
        x: (cx + r()) * step,
        y: (cy + r()) * step,
        rad: set.r0 + (set.r1 - set.r0) * r(),
        turn: r() * Math.PI,
        nx: Math.sin(tilt) * Math.cos(az),
        ny: Math.sin(tilt) * Math.sin(az),
        nz: Math.cos(tilt),
        metal: set.metal[0] + (set.metal[1] - set.metal[0]) * r(),
        bright: 0.85 + 0.15 * r(),
      })
    }
  }
  // Random order: which flake lies on top.
  for (let i = flakes.length - 1; i > 0; i--) {
    const j = Math.floor(r() * (i + 1))
    ;[flakes[i], flakes[j]] = [flakes[j], flakes[i]]
  }
  // Per pixel, per subsample: the index of the top flake there (-1 none).
  const SS = 4
  const top = new Int32Array(n * SS * SS).fill(-1)
  const wrap = (d) => d - SIZE * Math.round(d / SIZE)
  // Inside a regular hexagon of circumradius rad turned by `turn`.
  const inside = (f, dx, dy) => {
    const c = Math.cos(f.turn), s = Math.sin(f.turn)
    const u = Math.abs(dx * c + dy * s), v = Math.abs(-dx * s + dy * c)
    const apothem = f.rad * 0.866
    return v <= apothem && u * 0.866 + v * 0.5 <= apothem
  }
  flakes.forEach((f, k) => {
    const x0 = Math.floor(f.x - f.rad - 1), x1 = Math.ceil(f.x + f.rad + 1)
    const y0 = Math.floor(f.y - f.rad - 1), y1 = Math.ceil(f.y + f.rad + 1)
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const px = ((x % SIZE) + SIZE) % SIZE, py = ((y % SIZE) + SIZE) % SIZE
        for (let sy = 0; sy < SS; sy++) {
          for (let sx = 0; sx < SS; sx++) {
            const dx = wrap(px + (sx + 0.5) / SS - f.x), dy = wrap(py + (sy + 0.5) / SS - f.y)
            if (inside(f, dx, dy)) top[(py * SIZE + px) * SS * SS + sy * SS + sx] = k
          }
        }
      }
    }
  })
  const col = new Float32Array(n), metal = new Float32Array(n), rough = new Float32Array(n), nrm = new Float32Array(n * 3)
  for (let i = 0; i < n; i++) {
    let c = 0, m = 0, ro = 0, nx = 0, ny = 0, nz = 0
    for (let s = 0; s < SS * SS; s++) {
      const k = top[i * SS * SS + s]
      if (k < 0) {
        c += set.base
        m += set.baseMetal
        ro += set.rough
        nz += 1
      } else {
        const f = flakes[k]
        c += set.flakeCol * f.bright + set.base * (1 - f.bright)
        m += f.metal
        ro += set.flakeRough
        nx += f.nx
        ny += f.ny
        nz += f.nz
      }
    }
    const w = SS * SS
    col[i] = c / w
    metal[i] = m / w
    rough[i] = ro / w
    const len = Math.hypot(nx, ny, nz)
    nrm[i * 3] = nx / len
    nrm[i * 3 + 1] = ny / len
    nrm[i * 3 + 2] = nz / len
  }
  return { col, metal, rough, nrm, count: flakes.length }
}

const byte = (x) => Math.round(Math.min(1, Math.max(0, x)) * 255)
const png = (buf, channels) => sharp(buf, { raw: { width: SIZE, height: SIZE, channels } }).png({ compressionLevel: 9 }).toBuffer()

async function pictures(name, set, seed) {
  const d = draw(set, seed)
  const n = SIZE * SIZE
  const grey = (a) => {
    const b = Buffer.alloc(n * 3)
    for (let i = 0; i < n; i++) b[i * 3] = b[i * 3 + 1] = b[i * 3 + 2] = byte(a[i])
    return png(b, 3)
  }
  const normal = Buffer.alloc(n * 3)
  for (let i = 0; i < n; i++) {
    // OpenGL-style tangent space (green = up), as Roblox reads normal maps.
    normal[i * 3] = byte(d.nrm[i * 3] * 0.5 + 0.5)
    normal[i * 3 + 1] = byte(d.nrm[i * 3 + 1] * 0.5 + 0.5)
    normal[i * 3 + 2] = byte(d.nrm[i * 3 + 2] * 0.5 + 0.5)
  }
  const maps = {
    color: await grey(d.col),
    metalness: await grey(d.metal),
    roughness: await grey(d.rough),
    normal: await png(normal, 3),
  }
  console.log(`${name}: ${d.count} flakes`)
  return maps
}

const assets = existsSync(join(ROOT, 'tools/models/assets.json')) ? JSON.parse(readFileSync(join(ROOT, 'tools/models/assets.json'), 'utf8')) : {}
const images = {
  ...(existsSync(join(ROOT, 'tools/models/images.json')) ? JSON.parse(readFileSync(join(ROOT, 'tools/models/images.json'), 'utf8')) : {}),
  ...(existsSync(join(HERE, 'images.json')) ? JSON.parse(readFileSync(join(HERE, 'images.json'), 'utf8')) : {}),
}

const list = []
const variant = {}
let seed = 1207
for (const [name, set] of Object.entries(SETS)) {
  const maps = await pictures(name, set, seed++)
  variant[name] = {}
  for (const [map, buf] of Object.entries(maps)) {
    const hash = createHash('sha1').update(buf).digest('hex').slice(0, 10)
    const file = `${name}-${map}.png`
    writeFileSync(join(OUT, file), buf)
    const key = `${name}-${map}-${hash}`
    list.push({ name: key, file })
    const decal = assets[`paintflake:${key}`]
    const image = decal ? images[String(decal)] : undefined
    variant[name][map] = { key, decal: decal ?? null, image: image ?? null }
  }
}
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1) + '\n')

// The MaterialVariants. Their names are what Paint.apply sets (part.MaterialVariant); the client
// swaps the two names on phones (client/PaintFlake).
const PROP = { color: 'ColorMap', metalness: 'MetalnessMap', roughness: 'RoughnessMap', normal: 'NormalMap' }
const VARIANT_NAME = { full: 'CarPaint', lite: 'CarPaintLite' }
let ready = 0
for (const [name, maps] of Object.entries(variant)) {
  const done = Object.values(maps).every((m) => m.image)
  if (done) ready++
  const properties = { BaseMaterial: 'SmoothPlastic', StudsPerTile: STUDS_PER_TILE }
  if (done) for (const [map, m] of Object.entries(maps)) properties[PROP[map]] = `rbxassetid://${m.image}`
  const model = {
    className: 'MaterialVariant',
    properties,
    attributes: { Ready: done, Pictures: Object.values(maps).map((m) => m.key).join(',') },
  }
  writeFileSync(join(MATERIALS, `${VARIANT_NAME[name]}.model.json`), JSON.stringify(model, null, 2) + '\n')
  const missing = Object.entries(maps).filter(([, m]) => !m.image).map(([map, m]) => `${map}${m.decal ? ` (decal ${m.decal}, image id not looked up)` : ' (not uploaded)'}`)
  if (missing.length) console.log(`${VARIANT_NAME[name]} not ready: ${missing.join(', ')}`)
}
// Decals uploaded but with no image id yet: a Studio command-bar script that looks them up, prints
// the JSON for tools/paintflake/images.json, and puts the pictures on the variants in the open
// place (edit mode, never saved) so the coat can be play-tested at once (tools/studio/paintshots.luau).
const todo = Object.entries(variant).flatMap(([name, maps]) => Object.entries(maps).filter(([, m]) => m.decal && !m.image).map(([map, m]) => `{ ${m.decal}, "${VARIANT_NAME[name]}", "${PROP[map]}" }`))
if (todo.length) {
  writeFileSync(join(OUT, 'lookup.luau'), `-- Paste into Studio's command bar (Cartopia open, edit mode): prints tools/paintflake/images.json
-- and puts the pictures on the paint variants in this open place (don't save it).
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local out, filled = {}, {}
for _, e in { ${todo.join(', ')} } do
	local id, name, prop = e[1], e[2], e[3]
	local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
	local decal = ok and model and model:FindFirstChildWhichIsA("Decal", true)
	local image = decal and tonumber(string.match(decal.Texture, "%d+$"))
	table.insert(out, string.format('"%d": %s', id, if image then tostring(image) else "null"))
	local v = MaterialService:FindFirstChild(name)
	if image and v then
		v[prop] = "rbxassetid://" .. image
		filled[name] = (filled[name] or 0) + 1
	end
	if ok and model then model:Destroy() end
end
for name, n in filled do
	if n == 4 then MaterialService[name]:SetAttribute("Ready", true) end
end
print("{" .. table.concat(out, ", ") .. "}")
`)
  console.log(`${todo.length} paint flake pictures need their image ids: build/paintflake/lookup.luau`)
}
console.log(`${list.length} paint flake pictures, ${ready} of ${Object.keys(variant).length} variants ready`)
