// Draws the game's own building surfaces: for each one, three tiling pictures for a Roblox
// MaterialVariant, all made from procedural noise (no photos).
//
//   color      multiplied by the part's colour, averaging near white so a part keeps its colour
//   normal     which way each grain, joint and dent faces, worked out from the surface's height
//   roughness  where it's worn smooth (shines) and where it's dusty (doesn't)
//
//   glow       how much light comes through (the raised threads more): Roblox has no subsurface scattering, so an emissive mask stands in for it.
//              Used by the surface's twin, src/materials/SurfSunCloth.model.json: the same maps and the
//              mask, for the parts shared/SunCloth names (client/DayNight sets its strength).
//
// Writes build/surfaces/<name>-<map>.png and build/surfaces/list.json for tools/models/upload.mjs
// ("surface:<name>-<map>-<hash>"), then src/materials/Surf*.model.json. default.project.json
// puts each in MaterialService as the whole game's look for that material (FabricName), so a part
// needs nothing but its Material. A MaterialVariant's maps can't be set by scripts and take IMAGE ids, where an upload gives a decal id, so as with the car paint
// (tools/paintflake) the image ids are looked up once in Studio: build/surfaces/lookup.luau prints
// the JSON for tools/surfaces/images.json. Until every picture has one, the material is plain, so
// look the ids up before a new drawing is merged.
//
//   node tools/surfaces/build.mjs
//
// Every noise wraps at the picture's edge, so the pictures tile with no seam, and every random is
// seeded, so they never change by themselves.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT = join(ROOT, 'build/surfaces')
const MATERIALS = join(ROOT, 'src/materials')
const SIZE = 512

const hash = (x, y, seed) => {
  let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(seed, 1274126177)
  h = Math.imul(h ^ (h >>> 13), 1274126177)
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296
}
const mod = (a, n) => ((a % n) + n) % n
const lerp = (a, b, t) => a + (b - a) * t
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))

// Gradient noise, -1 to 1, wrapping every nx by ny cells. u, v: 0 to 1 across the picture.
function noise(u, v, nx, ny, seed) {
  const x = u * nx, y = v * ny, x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0
  const g = (i, j) => { const a = hash(mod(x0 + i, nx), mod(y0 + j, ny), seed) * Math.PI * 2; return Math.cos(a) * (fx - i) + Math.sin(a) * (fy - j) }
  const s = (t) => t * t * t * (t * (t * 6 - 15) + 10)
  return 1.5 * lerp(lerp(g(0, 0), g(1, 0), s(fx)), lerp(g(0, 1), g(1, 1), s(fx)), s(fy))
}
// Octaves of it, each finer and fainter.
function fbm(u, v, nx, ny, seed, octaves = 4, fade = 0.5) {
  let sum = 0, amp = 1, all = 0
  for (let o = 0; o < octaves; o++) { sum += amp * noise(u, v, nx << o, ny << o, seed + o * 17); all += amp; amp *= fade }
  return sum / all
}

// Each surface: the Roblox material it's drawn over (its own name if not given),
// studs one picture covers, how deep its relief is drawn and `at(u, v)` giving a spot's height
// (0 low to 1 high), its shade (times the part's colour) and its roughness.
//
// Only cloth, whose own Roblox material draws nearly three times too dark. Brick, asphalt, paving,
// concrete, stone, wood, metal, plaster, shingles and leaves were drawn too, put side by side with
// Roblox's own in Studio (2026-12-28 and 29) and taken out again: Roblox's looked as good or better.
export const SURFACES = {
  Fabric: {
    glow: 'SurfSunCloth', studs: 2, depth: 1.6,
    at(u, v) {
      const n = 56, a = Math.abs(Math.sin(u * n * Math.PI)), b = Math.abs(Math.sin(v * n * Math.PI)), over = (Math.floor(u * n) + Math.floor(v * n)) % 2
      const th = over ? a * (0.6 + 0.4 * b) : b * (0.6 + 0.4 * a), fold = fbm(u, v, 3, 3, 71, 3)
      return { h: 0.3 + th * 0.5 + fold * 0.3, c: 0.86 + th * 0.16 + fold * 0.07, r: 0.94 - th * 0.06 }
    },
  },
}

const byte = (x) => Math.round(clamp(x) * 255)

// A surface's maps as raw RGB pictures.
export function draw(s) {
  const n = SIZE * SIZE, h = new Float32Array(n), c = new Float32Array(n), r = new Float32Array(n)
  let mean = 0
  for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
    const p = s.at((x + 0.5) / SIZE, (y + 0.5) / SIZE), i = y * SIZE + x
    h[i] = p.h; c[i] = p.c; r[i] = p.r; mean += p.c / n
  }
  const color = Buffer.alloc(n * 3), roughness = Buffer.alloc(n * 3), normal = Buffer.alloc(n * 3)
  for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
    const i = y * SIZE + x, H = (dx, dy) => h[mod(y + dy, SIZE) * SIZE + mod(x + dx, SIZE)]
    // (Sobel slopes; OpenGL-style, green up, as Roblox reads normal maps.)
    const gx = (H(1, -1) + 2 * H(1, 0) + H(1, 1) - H(-1, -1) - 2 * H(-1, 0) - H(-1, 1)) / 8 * s.depth
    const gy = (H(-1, 1) + 2 * H(0, 1) + H(1, 1) - H(-1, -1) - 2 * H(0, -1) - H(1, -1)) / 8 * s.depth
    const len = Math.hypot(gx, gy, 1)
    normal[i * 3] = byte(-gx / len * 0.5 + 0.5); normal[i * 3 + 1] = byte(gy / len * 0.5 + 0.5); normal[i * 3 + 2] = byte(1 / len * 0.5 + 0.5)
    // The shade's average is held at 0.93, so no part turns darker or lighter by more than a touch.
    color.fill(byte(c[i] * 0.93 / mean), i * 3, i * 3 + 3)
    roughness.fill(byte(r[i]), i * 3, i * 3 + 3)
  }
  const maps = { color, normal, roughness }
  if (s.glow) {
    maps.glow = Buffer.alloc(n * 3)
    for (let i = 0; i < n; i++) maps.glow.fill(byte(0.35 + 0.65 * h[i]), i * 3, i * 3 + 3)
  }
  return maps
}

const json = (file) => (existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {})
const PROP = { color: 'ColorMap', normal: 'NormalMap', roughness: 'RoughnessMap' }

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const sharp = createRequire(process.env.SHARP_FROM ?? join(ROOT, 'tools/models/package.json'))('sharp')
  mkdirSync(OUT, { recursive: true })
  mkdirSync(MATERIALS, { recursive: true })
  const assets = json(join(ROOT, 'tools/models/assets.json'))
  const images = { ...json(join(ROOT, 'tools/models/images.json')), ...json(join(HERE, 'images.json')) }
  const list = [], drawn = {}
  for (const [name, s] of Object.entries(SURFACES)) {
    drawn[name] = {}
    for (const [map, raw] of Object.entries(draw(s))) {
      const png = await sharp(raw, { raw: { width: SIZE, height: SIZE, channels: 3 } }).png({ compressionLevel: 9 }).toBuffer()
      // (Hashed before it's a PNG, so a newer sharp doesn't upload the same picture again.)
      const key = `${name}-${map}-${createHash('sha1').update(raw).digest('hex').slice(0, 10)}`
      writeFileSync(join(OUT, `${name}-${map}.png`), png)
      list.push({ name: key, file: `${name}-${map}.png` })
      const decal = assets[`surface:${key}`]
      drawn[name][map] = { key, decal: decal ?? 0, image: images[key] ?? (decal ? images[String(decal)] : undefined) ?? 0 }
    }
  }
  writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1) + '\n')

  const used = Object.values(drawn).flatMap((maps) => Object.entries(maps).filter(([map]) => PROP[map]).map(([, m]) => m))
  const ready = used.every((m) => m.image)
  for (const [name, s] of Object.entries(SURFACES)) {
    const properties = { BaseMaterial: s.base ?? name, StudsPerTile: s.studs }
    if (ready) for (const [map, m] of Object.entries(drawn[name])) if (PROP[map]) properties[PROP[map]] = `rbxassetid://${m.image}`
    const write = (file, more = {}) => writeFileSync(join(MATERIALS, `${file}.model.json`), JSON.stringify({ className: 'MaterialVariant', properties: { ...properties, ...more }, attributes: { Ready: ready } }, null, 2) + '\n')
    write(`Surf${name}`)
    // (Dark until client/DayNight says how much sun there is.)
    if (s.glow) write(s.glow, ready && drawn[name].glow.image ? { EmissiveMaskContent: `rbxassetid://${drawn[name].glow.image}`, EmissiveStrength: 0 } : {})
  }
  // For Studio's command bar (a local copy, edit mode, never saved): looks up the image ids, prints
  // the JSON for tools/surfaces/images.json and puts the pictures on the variants to look at.
  const rows = Object.entries(drawn).flatMap(([name, maps]) => Object.entries(maps).filter(([, m]) => m.decal || m.image).map(([map, m]) => `\t{ ${m.decal}, ${m.image}, "Surf${name}", "${PROP[map] ?? ''}", "${m.key}" },`))
  writeFileSync(join(OUT, 'lookup.luau'), `local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local out = {}
for _, e in {
${rows.join('\n')}
} do
	local image = e[2]
	if image == 0 then
		local ok, model = pcall(InsertService.LoadAsset, InsertService, e[1])
		local decal = ok and model and model:FindFirstChildWhichIsA("Decal", true)
		image = decal and tonumber(string.match(decal.Texture, "%d+$")) or 0
	end
	table.insert(out, string.format('"%s": %d', e[5], image))
	local v = MaterialService:FindFirstChild(e[3])
	if v and e[4] ~= "" and image > 0 then
		v[e[4]] = "rbxassetid://" .. image
	end
end
print("{" .. table.concat(out, ", ") .. "}")
`)
  console.log(`${list.length} surface pictures, ${ready ? 'all ready' : `${used.filter((m) => !m.image).length} still need image ids`}`)
}
