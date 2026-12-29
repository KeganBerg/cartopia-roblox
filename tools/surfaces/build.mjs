// Draws the game's own building surfaces: for each one, three tiling pictures for a Roblox
// MaterialVariant, all made from procedural noise (no photos).
//
//   color      multiplied by the part's colour, averaging near white so a part keeps its colour
//   normal     which way each grain, joint and dent faces, worked out from the surface's height
//   roughness  where it's worn smooth (shines) and where it's dusty (doesn't)
//
//   metalness  only on Metal (bare metal, a little duller where it's smudged)
//   glow       only on Leaves and Fabric, how much light comes through (thin parts more, ribs and
//              seams less): Roblox has no subsurface scattering, so an emissive mask stands in for it.
//              Uploaded but not used yet (Rojo 7.6.1 writes a variant's EmissiveMaskContent).
//
// Writes build/surfaces/<name>-<map>.png and build/surfaces/list.json for tools/models/upload.mjs
// ("surface:<name>-<map>-<hash>"), then src/materials/Surf*.model.json (in MaterialService) and
// src/shared/SurfaceSet.luau, which shared/Surfaces reads. A MaterialVariant's maps can't be set by
// scripts and take IMAGE ids, where an upload gives a decal id, so as with the car paint
// (tools/paintflake) the image ids are looked up once in Studio: build/surfaces/lookup.luau prints
// the JSON for tools/surfaces/images.json. Until every picture has one, SurfaceSet.ready is false and
// the game keeps Roblox's stock materials.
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
const step = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }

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
// How far to the nearest scattered point (0 on it), and which one.
function cells(u, v, n, seed) {
  const x = u * n, y = v * n, x0 = Math.floor(x), y0 = Math.floor(y)
  let best = 9, id = 0
  for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) {
    const cx = mod(x0 + i, n), cy = mod(y0 + j, n)
    const d = Math.hypot(x0 + i + hash(cx, cy, seed) - x, y0 + j + hash(cx, cy, seed + 1) - y)
    if (d < best) { best = d; id = hash(cx, cy, seed + 2) }
  }
  return [best, id]
}

// Each surface: the Roblox material it's drawn over (its own name if not given),
// `also`: more variants wearing the same pictures over other materials, studs one picture covers, how deep its relief is drawn, and `at(u, v)` giving a
// spot's height (0 low to 1 high), its shade (times the part's colour) and its roughness.
export const SURFACES = {
  Brick: {
    studs: 6, depth: 5,
    at(u, v) {
      const rows = 12, across = 4
      const row = Math.floor(v * rows), wob = fbm(u, v, 24, 24, 3, 2) * 0.012
      const x = mod(u * across + (row % 2) * 0.5, across), col = Math.floor(x)
      // Distance in from the brick's edge, in picture widths.
      const ex = Math.min(x - col, 1 - (x - col)) / across, ey = Math.min(v * rows - row, 1 - (v * rows - row)) / rows
      const r = 0.006, in_ = Math.min(ex, ey) + wob * 0.18
      const face = step(r * 0.7, r * 1.9, in_)
      const id = hash(col, row, 5), grit = fbm(u, v, 48, 48, 7, 3), pits = step(0.25, 0.1, cells(u, v, 40, 9)[0]) * (id > 0.4 ? 1 : 0.3)
      return {
        h: lerp(0.18 + grit * 0.1, 0.8 + (id - 0.5) * 0.16 + grit * 0.1 - pits * 0.16, face),
        c: lerp(1.0 + grit * 0.08, 0.84 + id * 0.18 + grit * 0.12 - pits * 0.08, face),
        r: lerp(0.97, 0.78 + grit * 0.12 + (id - 0.5) * 0.1, face),
      }
    },
  },
  Concrete: {
    studs: 12, depth: 2.2,
    at(u, v) {
      const big = fbm(u, v, 3, 3, 11, 4), fine = fbm(u, v, 64, 64, 13, 3), [d, id] = cells(u, v, 34, 15)
      const pore = id > 0.9 ? step(0.17, 0.05, d) * 0.7 : 0
      return { h: 0.6 + fine * 0.22 + big * 0.12 - pore * 0.5, c: 0.95 + big * 0.1 + fine * 0.06 - pore * 0.16, r: 0.82 - big * 0.22 + fine * 0.08 }
    },
  },
  Limestone: {
    studs: 10, depth: 2.4,
    at(u, v) {
      const warp = fbm(u, v, 3, 3, 21, 3) * 0.05, beds = fbm(u + warp, v + warp, 2, 14, 23, 4), fine = fbm(u, v, 56, 56, 25, 3)
      const [d, id] = cells(u, v, 22, 27), pit = id > 0.78 ? step(0.24, 0.08, d) : 0
      return { h: 0.6 + beds * 0.18 + fine * 0.16 - pit * 0.35, c: 0.95 + beds * 0.12 + fine * 0.05 - pit * 0.1, r: 0.74 + beds * 0.14 + fine * 0.1 }
    },
  },
  Asphalt: {
    studs: 8, depth: 4,
    at(u, v) {
      // Crushed stone of two sizes set in tar, polished along the parts tyres have worn.
      const [d, id] = cells(u, v, 62, 31), [e, jd] = cells(u, v, 118, 37), worn = fbm(u, v, 3, 3, 33, 4), fine = fbm(u, v, 100, 100, 35, 2)
      const big = id > 0.45 ? step(0.5, 0.34, d) : 0, small = step(0.5, 0.3, e) * (1 - big)
      return {
        h: 0.25 + big * (0.3 + id * 0.25) + small * (0.12 + jd * 0.2) + fine * 0.08,
        c: 0.8 + big * (id - 0.6) * 0.5 + small * (jd - 0.4) * 0.3 + worn * 0.08 + fine * 0.04,
        r: 0.95 - big * 0.12 - Math.max(0, worn) * 0.12,
      }
    },
  },
  WoodPlanks: {
    studs: 6, depth: 3,
    at(u, v) {
      const n = 6, k = Math.floor(v * n), f = v * n - k, id = hash(k, 1, 41), gap = step(0.0, 0.045, Math.min(f, 1 - f))
      const warp = fbm(u, v, 2, 12, 43 + k, 3) * 0.9
      const grain = Math.sin((f * 5 + warp + id * 9) * Math.PI * 2) * 0.5 + 0.5, fibre = fbm(u, v, 6, 128, 45, 3)
      const end = Math.abs(mod(u - id + 0.5, 1) - 0.5), join_ = step(0.0, 0.004, end)
      const g = gap * join_
      return { h: lerp(0.05, 0.7 + grain * 0.06 + fibre * 0.14 + (id - 0.5) * 0.14, g), c: lerp(0.5, 0.86 + (id - 0.5) * 0.18 + grain * 0.1 + fibre * 0.12, g), r: lerp(0.95, 0.62 + fibre * 0.16 - grain * 0.08, g) }
    },
  },
  Wood: {
    studs: 5, depth: 1.3,
    at(u, v) {
      const warp = fbm(u, v, 2, 5, 51, 3), grain = Math.sin((v * 13 + warp * 1.7) * Math.PI * 2) * 0.5 + 0.5, fibre = fbm(u, v, 5, 120, 53, 3)
      return { h: 0.6 + grain * 0.07 + fibre * 0.16, c: 0.91 + grain * 0.045 + fibre * 0.07, r: 0.56 + fibre * 0.12 - grain * 0.05 }
    },
  },
  // Hand-set stones with worn, rounded tops, in rows, no two quite alike.
  Cobblestone: {
    studs: 9, depth: 6,
    at(u, v) {
      const rows = 12, across = 12, bend = fbm(u, v, 6, 6, 101, 2) * 0.012
      const y = mod(v + bend, 1) * rows, row = Math.floor(y), x = mod(u * across + (row % 2) * 0.5 + bend * 6, across), col = Math.floor(x)
      const id = hash(col, row, 103), jd = hash(col, row, 105), gx = Math.min(x - col, 1 - (x - col)), gy = Math.min(y - row, 1 - (y - row))
      // (Rounded corners: how far in from the joint, less near a corner.)
      const m = 0.24, in_ = m - Math.hypot(Math.max(0, m - gx), Math.max(0, m - gy)), dome = step(0.03, 0.24, in_), grit = fbm(u, v, 60, 60, 107, 3)
      return { h: 0.12 + dome * (0.55 + (id - 0.5) * 0.14) + grit * 0.09, c: lerp(0.66, 0.88 + (jd - 0.5) * 0.2, dome) + grit * 0.09, r: 0.92 - dome * 0.2 + grit * 0.08 }
    },
  },
  // Brick pavers laid flat and close, their edges slightly eased.
  Pavement: {
    studs: 8, depth: 4,
    at(u, v) {
      const rows = 16, across = 8, row = Math.floor(v * rows), x = mod(u * across + (row % 2) * 0.5, across), col = Math.floor(x)
      const id = hash(col, row, 111), e = Math.min(Math.min(x - col, 1 - (x - col)) / across, Math.min(v * rows - row, 1 - (v * rows - row)) / rows)
      const face = step(0.0015, 0.0065, e), grit = fbm(u, v, 56, 56, 113, 3), worn = fbm(u, v, 3, 3, 115, 3)
      return { h: lerp(0.2, 0.7 + (id - 0.5) * 0.1 + grit * 0.12, face), c: lerp(0.7, 0.9 + (id - 0.5) * 0.16 + grit * 0.09 + worn * 0.06, face), r: lerp(0.95, 0.8 + grit * 0.1 - worn * 0.12, face) }
    },
  },
  // Trowelled render: broad soft swells and a fine sand grain.
  Plaster: {
    also: { Trim: 'SmoothPlastic' }, studs: 10, depth: 1.8,
    at(u, v) {
      const swell = fbm(u, v, 5, 5, 121, 3), sand = fbm(u, v, 80, 80, 123, 3), big = fbm(u, v, 2, 2, 125, 3)
      return { h: 0.5 + swell * 0.3 + sand * 0.16, c: 0.95 + big * 0.05 + sand * 0.04, r: 0.84 + sand * 0.08 - swell * 0.08 }
    },
  },
  Metal: {
    metal: 0.6, studs: 5, depth: 0.35,
    at(u, v) {
      const brush = fbm(u, v, 3, 160, 61, 2), smudge = fbm(u, v, 4, 4, 63, 4)
      return { h: 0.5 + brush * 0.2 + smudge * 0.1, c: 0.96 + brush * 0.025 + smudge * 0.04, r: 0.4 + brush * 0.05 + smudge * 0.26 }
    },
  },
  Fabric: {
    glow: true, studs: 3, depth: 1.6,
    at(u, v) {
      const n = 56, a = Math.abs(Math.sin(u * n * Math.PI)), b = Math.abs(Math.sin(v * n * Math.PI)), over = (Math.floor(u * n) + Math.floor(v * n)) % 2
      const th = over ? a * (0.6 + 0.4 * b) : b * (0.6 + 0.4 * a), fold = fbm(u, v, 3, 3, 71, 3)
      return { h: 0.3 + th * 0.5 + fold * 0.3, c: 0.86 + th * 0.16 + fold * 0.07, r: 0.94 - th * 0.06 }
    },
  },
  // Overlapping pointed leaves, each lying its own way with a rib down its middle.
  Leaves: {
    base: 'Grass', glow: true, studs: 4, depth: 6,
    at(u, v) {
      const n = 13, x = u * n, y = v * n, x0 = Math.floor(x), y0 = Math.floor(y)
      let top = -1, out = { h: 0.08, c: 0.5, r: 0.95 }
      for (let j = -2; j <= 2; j++) for (let i = -2; i <= 2; i++) for (let k = 0; k < 2; k++) {
        const cx = mod(x0 + i, n), cy = mod(y0 + j, n), seed = 81 + k * 7, id = hash(cx, cy, seed + 2)
        if (id < top) continue
        const dx = x - (x0 + i + hash(cx, cy, seed)), dy = y - (y0 + j + hash(cx, cy, seed + 1)), a = hash(cx, cy, seed + 3) * Math.PI * 2
        const along = (dx * Math.cos(a) + dy * Math.sin(a)) / 1.05, over = (-dx * Math.sin(a) + dy * Math.cos(a)) / 0.5
        if (Math.abs(along) >= 1) continue
        const wide = (1 - along * along) * (1 - along * 0.25), side = Math.abs(over) / wide
        if (side >= 1) continue
        const rib = step(0.12, 0.02, Math.abs(over)), vein = Math.max(0, Math.sin((along - Math.abs(over) * 0.5) * 22)) * 0.04
        top = id
        out = { h: 0.25 + id * 0.45 + (1 - side * side) * 0.16 - rib * 0.07 - vein, c: 0.72 + id * 0.3 + rib * 0.06 - vein * 0.8 - side * side * 0.1, r: 0.52 + (1 - id) * 0.25 }
      }
      return out
    },
  },
  Shingles: {
    base: 'RoofShingles', studs: 7, depth: 4,
    at(u, v) {
      const rows = 9, across = 7, row = Math.floor(v * rows), f = v * rows - row, x = mod(u * across + (row % 2) * 0.5, across), col = Math.floor(x), g = x - col
      const id = hash(col, row, 91), slot = step(0, 0.05, Math.min(g, 1 - g)), grit = fbm(u, v, 80, 80, 93, 3)
      return { h: lerp(0.1, 0.3 + f * 0.5 + (id - 0.5) * 0.1 + grit * 0.12, slot), c: lerp(0.6, 0.84 + (id - 0.5) * 0.24 + f * 0.1 + grit * 0.12, slot) * lerp(0.72, 1, step(0, 0.12, f)), r: 0.9 + grit * 0.08 }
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
  if (s.metal) {
    maps.metalness = Buffer.alloc(n * 3)
    for (let i = 0; i < n; i++) maps.metalness.fill(byte(s.metal * (1.3 - r[i] * 0.75)), i * 3, i * 3 + 3)
  }
  if (s.glow) {
    maps.glow = Buffer.alloc(n * 3)
    for (let i = 0; i < n; i++) maps.glow.fill(byte(0.35 + 0.65 * h[i]), i * 3, i * 3 + 3)
  }
  return maps
}

const json = (file) => (existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {})
const PROP = { color: 'ColorMap', normal: 'NormalMap', roughness: 'RoughnessMap', metalness: 'MetalnessMap' }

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
  const wears = Object.entries(SURFACES).flatMap(([name, s]) => [[name, s.base ?? name, name, s], ...Object.entries(s.also ?? {}).map(([v, base]) => [v, base, name, s])])
  for (const [variant, base, name, s] of wears) {
    const properties = { BaseMaterial: base, StudsPerTile: s.studs }
    if (ready) for (const [map, m] of Object.entries(drawn[name])) if (PROP[map]) properties[PROP[map]] = `rbxassetid://${m.image}`
    writeFileSync(join(MATERIALS, `Surf${variant}.model.json`), JSON.stringify({ className: 'MaterialVariant', properties, attributes: { Ready: ready } }, null, 2) + '\n')
  }
  writeFileSync(join(ROOT, 'src/shared/SurfaceSet.luau'), `--!strict
-- Generated by tools/surfaces/build.mjs: the game's own surfaces (MaterialVariants in MaterialService),
-- by the Roblox material each is drawn over, and whether their pictures are all uploaded.
return {
	ready = ${ready},
	variants = {
${Object.entries(SURFACES).map(([name, s]) => `\t\t${s.base ?? name} = "Surf${name}",`).join('\n')}
	} :: { [string]: string },
}
`)

  const variantsOf = (name) => wears.filter((w) => w[2] === name).map((w) => `"Surf${w[0]}"`).join(', ')
  // For Studio's command bar (a local copy, edit mode, never saved): looks up the image ids, prints
  // the JSON for tools/surfaces/images.json and puts the pictures on the variants to look at.
  const rows = Object.entries(drawn).flatMap(([name, maps]) => Object.entries(maps).filter(([, m]) => m.decal || m.image).map(([map, m]) => `\t{ ${m.decal}, ${m.image}, { ${variantsOf(name)} }, "${PROP[map] ?? ''}", "${m.key}" },`))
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
	for _, name in e[3] do
		local v = MaterialService:FindFirstChild(name)
		if v and e[4] ~= "" and image > 0 then
			v[e[4]] = "rbxassetid://" .. image
		end
	end
end
print("{" .. table.concat(out, ", ") .. "}")
`)
  console.log(`${list.length} surface pictures, ${ready ? 'all ready' : `${used.filter((m) => !m.image).length} still need image ids`}`)
}
