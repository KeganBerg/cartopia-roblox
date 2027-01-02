// Turns the web game's 3D models into Roblox parts.
//
//   node tools/models/build.mjs <web repo>            render the web game's models, then convert
//   node tools/models/build.mjs --json <export.json>  convert an earlier render
//   node tools/models/build.mjs --ids                 only put newly uploaded ids into what's converted
//   node tools/models/build.mjs --key <web repo>      the name of every model as drawn now (parts.mjs)
//   node tools/models/build.mjs --made-key <web repo> and as converted now
//
// 1. export.test.tsx renders every building and car with the web game's own code and lists each
//    mesh it drew: shape, place, size and look.
// 2. Shapes Roblox has built in become plain parts: boxes, round cylinders, discs, flat panels and
//    balls. Everything else (car bodies, cones, rings, lathed shapes) becomes a mesh, simplified a
//    little where it is much denser than Roblox needs, and saved as .glb files that upload.mjs
//    uploads to Roblox.
// 3. Writes src/shared/Models/Catalog.luau (every model's parts) and src/shared/Models/Meshes.luau
//    (each mesh's size and the Roblox asset it lives in, from tools/models/assets.json).
//
// One web unit is SCALE studs: a car is about 12 studs long, a tile 20.

import { ROLES as DOG_ROLES } from './props/dogs.mjs'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { pictured, writeCarShapes } from '../carshape/shape.mjs'
import { copyFileSync, cpSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { draw, drawParts, setKey } from './parts.mjs'
import { MeshoptSimplifier } from 'meshoptimizer'
import { farCar } from './far.mjs'
import { chequer, frameSign, markPads, mendBuilding, polishBuilding, pumpFaces, settleFaces, widenSigns } from './walk.mjs'
import { parkCars } from './parked.mjs'
import { cutDoors } from './doors.mjs'
import { tuckWells } from './wells.mjs'
import { freeBrakes } from './brakes.mjs'
import { panes } from './panes.mjs'
import { signals } from './signals.mjs'
import { exhaustText, findExhausts } from './exhausts.mjs'
import { kartScene } from './props/kartart.mjs'
import { dressFar, dressStrip } from './props/venueart.mjs'
import { carton, cone, gantry, grandstand, prizebox, worker, palmtree, marram } from './props/kartprops.mjs'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT_DIR = join(ROOT, 'src/shared/Models')
const LEVELS_DIR = join(ROOT, 'src/server/Levels')
const GLB_DIR = join(ROOT, 'build/meshes')
const TEX_DIR = join(ROOT, 'build/textures')
const ASSETS = join(HERE, 'assets.json')

export const SCALE = 10
// Thinnest a part may be (studs). Flat panels and discs get this thickness.
const THIN = 0.05
// Thickness of a pad lying on a sidewalk (studs), enough to stay clear of the paving at a distance.
const PAD = 0.3
// Countryside meshes are merged per MERGE_CHUNK studs of ground, up to MERGE_TRIS triangles each
// (Roblox takes up to 20,000 a mesh).
const MERGE_CHUNK = 700
const MERGE_TRIS = 10000
// The drag strips, always seen looking down them, merge over bigger patches with the street down
// the middle of one, so a strip is fewer parts (props/venueart.mjs cuts its shapes the same way).
// Each is a model of its own beside the web's plain one ("race:beach" -> "race:scene-beach"), which
// the game falls back on while a sculpted one's meshes aren't all in.
const VENUE = /^race:(main|beach|desert|snow|farm|docks)(:|$)/
const STRIP = /^race:scene-/
const STRIP_CHUNK = 1000
// The far land (horizon:land) reaches 15,000 studs out and is only ever seen from afar, so it
// merges over bigger patches (a part can measure at most 2,048 studs).
const HORIZON_CHUNK = 2000
// and rounds its colours more coarsely, so fewer looks share each patch.
const HORIZON_SHADE = 20
// The countryside's far copy (horizon:landscape, tools/landfar) comes with its own few clean
// colours (export.test.tsx snaps each facet to one): kept exactly, and not drawn together with
// the far land's (rounded to 20 steps, its greys took on the far mountains' pink).
const LANDSCAPE = 'horizon:landscape'
// Its trees (horizon:landtrees): their own few colours too, merged per TREE_CHUNK-stud square
// (each square's trees come as one mesh, export.test.tsx landfarMesh), never into the far land's
// backing, so client/Horizon can hide the squares near the camera, where the real trees stand.
const LANDTREES = 'horizon:landtrees'
const TREE_CHUNK = 700
const ownShade = (owner) => (owner === LANDSCAPE || owner === LANDTREES ? 1 : HORIZON_SHADE)
// Then its looks are drawn together: each look takes the colour of the most-used look within this
// distance (RGB, of 255) of it. Every look is a mesh per patch, so fewer looks are far fewer parts
// (5,249 to about 1,900), and the land's main colours, the most used, stay exactly as they were.
const HORIZON_NEAR = 34
// Under the far land, a backing: per HULL_CHUNK studs of ground, all its triangles welded into
// one closed surface of one colour (their average), simplified to within HULL_ERROR studs and
// sunk HULL_SINK studs in along its normals. Roblox draws far meshes in less detail and drops
// whole triangles from the land's colour meshes (each triangle there is an island of its own),
// which left black holes down the hills; the backing shows through them instead. A welded
// surface keeps closed when Roblox simplifies it, and sunk deeper than its error it stays hidden
// under the land wherever the land is whole.
// Where the far land's faces meet at a fold sharper than this (degrees), it stays a hard edge; gentler
// ones are shaded smooth (see weld).
const LAND_CREASE = 50
const HULL_CHUNK = 2000
const HULL_ERROR = 12
const HULL_SINK = 30
// In the countryside's far copy only faces at least this upright (normal's y, ~45 degrees) back it.
const HULL_GROUND_UP = 0.7
// A triangle's normal's upward part (1 flat facing up, 0 a wall, -1 facing down).
function upFacing(tri) {
  const e1 = tri[1].map((x, k) => x - tri[0][k]), e2 = tri[2].map((x, k) => x - tri[0][k])
  const n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]
  const len = Math.hypot(...n)
  return len > 0 ? Math.abs(n[1]) / len : 0
}
// Countryside colours are rounded to steps of this much (of 255) so near shades merge.
const MERGE_SHADE = 14
// Spheres at least this wide (studs) in a race venue are its sky dome, left out (Roblox has its own sky).
const SKY_DOME = 400
// Race venue pieces smaller than this (studs, longest side) are merged like the countryside, plain
// blocks included: a farm strip is 30,000 pieces. Bigger ones (the road, the ground) stay parts,
// cut into lengths of at most LONGEST, the most a Roblox part can measure.
const RACE_SMALL = 60
const LONGEST = 2000
// Flat race pieces lower than this (web units) are ground layers (see the layer spread in convert).
const RACE_LAYERS = 0.06
// A mesh pack (one uploaded model) holds up to this many triangles.
const PACK_TRIS = 60000
// Meshes denser than this many triangles are simplified, keeping the shape within ERROR of its size.
const DENSE = 400
const KEEP = 0.4
const ERROR = 0.004
// The cars standing about in a building or a scene (showrooms, driveways, scrapyards) are scenery:
// their densest meshes (over LEAN.dense triangles) are drawn with fewer.
const LEAN = { dense: 2500, keep: 0.2, error: 0.012 }
// Cars are looked at up close, and their lamps, badges and pillars have to stay round: each separate
// shape in a car's mesh is simplified on its own, to within CAR.own of its own size (CAR.most web
// units at most), and none bigger than CAR.bit keeps less than CAR.keep of its triangles.
const CAR = { own: 0.022, most: 0.002, keep: 0.34, small: 24, bit: 0.3 }

// ---------------------------------------------------------------------------------------------
// Rendering

// How far (studs, each way from its middle) the shared world's ground reaches, as server/World
// works it out: half a plot past the last ring, and 600 more. The far land starts there.
function worldReach() {
  const src = readFileSync(join(ROOT, 'src/server/World.luau'), 'utf8')
  const pitch = Number(src.match(/World\.PITCH = (\d+)/)?.[1])
  const rings = Number(src.match(/local RINGS = (\d+)/)?.[1])
  const outskirts = Number(src.match(/local OUTSKIRTS = (\d+)/)?.[1])
  if (!pitch || !rings || !outskirts) throw new Error('server/World.luau has no PITCH, RINGS or OUTSKIRTS')
  // The farmland past the countryside's mountains (none before it was added).
  const farmland = Number(src.match(/local FARMLAND = (\d+)/)?.[1] ?? 0)
  return (rings + 0.5) * pitch + outskirts + farmland
}

// Velora City (shared/Metro): the far land under it and its highway is flattened to just under
// the streets, or its hills stand up through them. "yaw,u0,u1,v0,v1,y,half,out" in studs.
function cityBox() {
  const src = readFileSync(join(ROOT, 'src/shared/Metro.luau'), 'utf8')
  const yaw = src.match(/Metro\.YAW = (-?\d+) \* math\.pi \/ (\d+)/)
  const [, u0, u1] = src.match(/Metro\.U0, Metro\.U1 = (-?\d+), (-?\d+)/) ?? []
  const [, v0, v1] = src.match(/Metro\.V0, Metro\.V1 = (-?\d+), (-?\d+)/) ?? []
  const y = src.match(/Metro\.Y = (\d+)/)?.[1]
  const half = src.match(/Metro\.HIGHWAY_HALF = (\d+)/)?.[1]
  if (!yaw || !u0 || !v0 || !y || !half) throw new Error('shared/Metro.luau: no YAW, U0/U1, V0/V1, Y or HIGHWAY_HALF')
  // How far its outskirts' own ground (shared/MetroEdge) reaches past the city's: the far land
  // lies pressed down under all of it.
  const out = readFileSync(join(ROOT, 'src/shared/MetroEdge.luau'), 'utf8').match(/MetroEdge\.OUT = (\d+)/)?.[1]
  if (!out) throw new Error('shared/MetroEdge.luau: no OUT')
  return [(Number(yaw[1]) * Math.PI) / Number(yaw[2]), u0, u1, v0, v1, y, half, out].join(',')
}

// The Sundown Badlands (shared/Desert): its box in its own frame (u across the +x/+z diagonal, v
// out along it, in studs), the high ground's far sides included. The far land lies pressed down
// under all of it.
function desertBox() {
  const src = readFileSync(join(ROOT, 'src/shared/Desert.luau'), 'utf8')
  const num = (name) => {
    const m = src.match(new RegExp(`Desert\\.${name} = (\\d+)`))
    if (!m) throw new Error(`shared/Desert.luau: no ${name}`)
    return Number(m[1])
  }
  const half = num('U_HALF'), vEnd = num('V_END'), out = num('OUT')
  const corner = worldReach() * Math.SQRT2
  return [-half - out, half + out, corner - half - out, vEnd + out].join(',')
}

// Snowcrest Peaks (shared/Snowcrest): the same past the +x/-z corner (u across that diagonal, v out
// along it, in studs). The far land lies pressed down under all of it.
function snowBox() {
  const src = readFileSync(join(ROOT, 'src/shared/Snowcrest.luau'), 'utf8')
  const num = (name) => {
    const m = src.match(new RegExp(`Snow\\.${name} = (\\d+)`))
    if (!m) throw new Error(`shared/Snowcrest.luau: no ${name}`)
    return Number(m[1])
  }
  const half = num('U_HALF'), vEnd = num('V_END'), out = num('OUT')
  const corner = worldReach() * Math.SQRT2
  return [-half - out, half + out, corner - half - out, vEnd + out].join(',')
}

// The Lost Valley behind the -x/+z corner (shared/LostValley): its middle and how far out its ring of
// cliffs reaches, in studs; empty while it's closed (Valley.OPEN), when the far land stays as it is.
function lostBox() {
  const src = readFileSync(join(ROOT, 'src/shared/LostValley.luau'), 'utf8')
  if (!/^Valley\.OPEN = true$/m.test(src)) return ''
  const mid = src.match(/^Valley\.X, Valley\.Z = (-?\d+), (-?\d+)/m)
  const r = src.match(/^Valley\.R = (\d+)/m), out = src.match(/^Valley\.OUT = (\d+)/m)
  if (!mid || !r || !out) throw new Error('shared/LostValley.luau: no X, Z, R or OUT')
  return [mid[1], mid[2], Number(r[1]) + Number(out[1]) + 110].join(',')
}

// The two rounds of far land under Blackgull's sea, "x,z,r;x,z,r", in studs: its tunnel and landing,
// and the island in its fog (shared/Blackgull); empty while it's closed.
function gullBox() {
  const src = readFileSync(join(ROOT, 'src/shared/Blackgull.luau'), 'utf8')
  if (!/^Blackgull\.OPEN = true$/m.test(src)) return ''
  const mid = src.match(/^Blackgull\.X, Blackgull\.Z = (-?\d+), (-?\d+)/m)
  if (!mid) throw new Error('shared/Blackgull.luau: no X, Z')
  return `${mid[1]},-6400,700;${mid[1]},${Number(mid[2]) + 500},2600`
}

// What the export is told about this world.
export const exportEnv = () => ({ RBX_WORLD_REACH: String(worldReach()), RBX_CITY: cityBox(), RBX_DESERT: desertBox(), RBX_SNOW: snowBox(), RBX_LOST: lostBox(), RBX_GULL: gullBox(), RBX_ROOT: ROOT })
// Settings for a quick look at a few models (export.test.tsx): drawn afresh in one go, never kept.
const QUICK = ['RBX_ONLY', 'RBX_CARS', 'RBX_BUILDINGS', 'RBX_LEVELS', 'RBX_MODS']

function render(web) {
  const test = join(web, 'src/__rbx_export__.test.tsx')
  const out = join(ROOT, 'build/models.json')
  mkdirSync(dirname(out), { recursive: true })
  copyFileSync(join(HERE, 'export.test.tsx'), test)
  try {
    execFileSync('npx', ['vitest', 'run', 'src/__rbx_export__.test.tsx'], {
      cwd: web,
      stdio: 'inherit',
      // (Every model's shapes are in memory at once, past Node's own 4 GB limit; the runner has 16.)
      env: { ...process.env, NODE_OPTIONS: `${process.env.NODE_OPTIONS ?? ''} --max-old-space-size=11000`.trim(), RBX_MODELS_OUT: out, ...exportEnv() },
    })
  } finally {
    rmSync(test, { force: true })
  }
  return out
}

// ---------------------------------------------------------------------------------------------
// Small vector helpers on three.js column-major matrices

const col = (e, i) => [e[i * 4], e[i * 4 + 1], e[i * 4 + 2]]
const len = (v) => Math.hypot(v[0], v[1], v[2])
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const scale = (v, k) => [v[0] * k, v[1] * k, v[2] * k]
const neg = (v) => [-v[0], -v[1], -v[2]]
const near = (a, b, tol = 0.02) => Math.abs(a - b) <= tol * Math.max(Math.abs(a), Math.abs(b), 1e-6)
const apply = (e, p) => [
  e[0] * p[0] + e[4] * p[1] + e[8] * p[2] + e[12],
  e[1] * p[0] + e[5] * p[1] + e[9] * p[2] + e[13],
  e[2] * p[0] + e[6] * p[1] + e[10] * p[2] + e[14],
]

// Splits a transform into position, unit axes (columns) and per-axis scale. Null when the axes
// are skewed or mirrored, which Roblox parts can't show (those meshes get their transform baked in).
function decompose(e) {
  const c = [col(e, 0), col(e, 1), col(e, 2)]
  const s = c.map(len)
  if (s.some((x) => x < 1e-9)) return null
  const u = c.map((v, i) => scale(v, 1 / s[i]))
  if (Math.abs(dot(u[0], u[1])) > 1e-3 || Math.abs(dot(u[0], u[2])) > 1e-3 || Math.abs(dot(u[1], u[2])) > 1e-3) return null
  const cr = [u[0][1] * u[1][2] - u[0][2] * u[1][1], u[0][2] * u[1][0] - u[0][0] * u[1][2], u[0][0] * u[1][1] - u[0][1] * u[1][0]]
  return { p: [e[12], e[13], e[14]], axes: u, s, mirrored: dot(cr, u[2]) < 0 }
}

// decompose for a transform that is only nearly square: its axes straightened out, longest first.
function squared(e) {
  const c = [col(e, 0), col(e, 1), col(e, 2)]
  const s = c.map(len)
  if (s.some((x) => x < 1e-9)) return null
  const order = [0, 1, 2].sort((a, b) => s[b] - s[a])
  const u = []
  for (const i of order) {
    let v = c[i]
    for (const j of Object.keys(u)) v = v.map((x, k) => x - dot(c[i], u[j]) * u[j][k])
    u[i] = scale(v, 1 / len(v))
  }
  const fixed = [u[0], u[1], u[2]]
  const cr = [fixed[0][1] * fixed[1][2] - fixed[0][2] * fixed[1][1], fixed[0][2] * fixed[1][0] - fixed[0][0] * fixed[1][2], fixed[0][0] * fixed[1][1] - fixed[0][1] * fixed[1][0]]
  return { p: [e[12], e[13], e[14]], axes: fixed, s, mirrored: dot(cr, fixed[2]) < 0 }
}

// Unit axes (columns) to a quaternion [x, y, z, w], for CFrame.new(x, y, z, qx, qy, qz, qw).
function quat([X, Y, Z]) {
  const m00 = X[0], m01 = Y[0], m02 = Z[0]
  const m10 = X[1], m11 = Y[1], m12 = Z[1]
  const m20 = X[2], m21 = Y[2], m22 = Z[2]
  const tr = m00 + m11 + m22
  let q
  if (tr > 0) {
    const s = Math.sqrt(tr + 1) * 2
    q = [(m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s, s / 4]
  } else if (m00 > m11 && m00 > m22) {
    const s = Math.sqrt(1 + m00 - m11 - m22) * 2
    q = [s / 4, (m01 + m10) / s, (m02 + m20) / s, (m21 - m12) / s]
  } else if (m11 > m22) {
    const s = Math.sqrt(1 + m11 - m00 - m22) * 2
    q = [(m01 + m10) / s, s / 4, (m12 + m21) / s, (m02 - m20) / s]
  } else {
    const s = Math.sqrt(1 + m22 - m00 - m11) * 2
    q = [(m02 + m20) / s, (m12 + m21) / s, s / 4, (m10 - m01) / s]
  }
  const n = Math.hypot(...q)
  return q.map((x) => x / n)
}

// ---------------------------------------------------------------------------------------------
// Looks: colour, see-through, material and glow

// Base colours of the web game's painted ground textures (textures.ts), drawn in Roblox with the
// matching material so paving and asphalt keep some of their grain.
const TEXTURED = { '#eadfc8': 'Pavement', '#9ba1a8': 'Asphalt' }

// The Roblox material nearest each of the web game's hand-drawn textures (scene/textures.ts), for
// buildings: players walk right up to them, where a flat colour reads as an untextured wall. Ground
// textures (grass, asphalt) stay as they are: the town's ground is drawn to its own rules.
const TEX_MATERIAL = {
  brickTex: 'Brick',
  sidingTex: 'WoodPlanks',
  shingleTex: 'RoofShingles',
  gravelTex: 'Pebble',
  concreteTex: 'Concrete',
  paverTex: 'Pavement',
  corrugatedTex: 'Metal',
  shutterTex: 'Metal',
  containerTex: 'Metal',
  // (Not curtainTex: that's a curtain wall, the office towers' glass, drawn with its own window
  // picture (lookKey glass), not cloth. As Fabric it read as dull grey-blue felt.)
  sandTex: 'Sand',
  beachSandTex: 'Sand',
  snowTex: 'Snow',
  soilTex: 'Ground',
  dirtTex: 'Ground',
  windowTex: 'Glass',
}

// The windows walk.mjs adds to bare walls: a pale frame round dark glass.
const WINDOW_FRAME = { c: '#eceff1', o: 1 }
const WINDOW_GLASS = { c: '#5b7a90', o: 1, tex: 'windowTex' }

// The season's lawn, for buildings' yards: snow in winter, like the town's own lawn round them
// (client/SeasonLook MEADOW_SNOW), and the season's green the rest of the year. The web paints a
// yard with its grass picture over white, which came out as a plain white slab.
let lawn = { season: 'summer', grass: '#7cc54e' }
const WINTER_LAWN = '#f7fbff'

function lookKey(look, paint, building = false) {
  const yard = building && ((look.tex === 'grassTex' && look.c === '#ffffff') || (!look.tex && look.c === lawn.grass))
  const c = yard ? (lawn.season === 'winter' ? WINTER_LAWN : lawn.grass) : look.c
  const transparency = Math.round((1 - look.o) * 100) / 100
  // Lit glow (emissive or unlit bright colours on signs and lamps) shows as Neon.
  let material = 'SmoothPlastic'
  if (look.e && look.e !== '#000000') material = 'Neon'
  else if (transparency > 0.05 && (look.rough ?? 1) < 0.35) material = 'Glass'
  // (The baked vertex-colour material the web game uses for kit pieces and plants reports metalness
  // 1 with roughness 1; that's not metal.)
  else if ((look.met ?? 0) > 0.6 && (look.rough ?? 1) < 0.8) material = 'Metal'
  else if (yard && lawn.season === 'winter') material = 'Snow'
  else if (TEXTURED[c]) material = TEXTURED[c]
  else if (building && TEX_MATERIAL[look.tex]) material = TEX_MATERIAL[look.tex]
  // (Sculpted race scenery says its own material.)
  if (look.mat) material = look.mat
  const color = material === 'Neon' && look.e ? look.e : c
  // Curtain glass (export.test.tsx curtainTile): its window picture's size in studs, which Builder
  // tiles over it; club: it glows with the nightclub (Rave Mode's colours).
  const glass = look.tile && material === 'SmoothPlastic' ? look.tile.map((x) => Math.round(x * SCALE * 100) / 100) : null
  return { color, transparency, material, text: look.text ?? null, paint: !!paint, glass, club: !!(glass && look.club), ...(look.live ? { live: look.live } : {}) }
}

// ---------------------------------------------------------------------------------------------
// Meshes

// The triangles of a geometry (or of one of its material groups), as positions, normals and
// indices, split by vertex colour when it has them (each colour becomes its own mesh). The far
// land's (far) are read as three.js stores them, in linear light, and rounded to HORIZON_SHADE
// steps there and then: its terrain has a shade of its own on every facet.
const toSrgb = (x) => (x <= 0.0031308 ? x * 12.92 : 1.055 * x ** (1 / 2.4) - 0.055)
function trianglesOf(geo, group, far = false, step = HORIZON_SHADE) {
  const g = group === undefined ? null : geo.groups?.[group]
  const start = g ? g.start : 0
  const end = g ? Math.min(geo.idx.length, g.start + g.count) : geo.idx.length
  const byColor = new Map()
  for (let i = start; i + 2 < end; i += 3) {
    const tri = [geo.idx[i], geo.idx[i + 1], geo.idx[i + 2]]
    let key = ''
    if (geo.col) {
      const v = tri[0] * 3
      const level = far ? (x) => Math.min(255, Math.round((toSrgb(x) * 255) / step) * step) : (x) => Math.round(x * 255)
      key = '#' + [geo.col[v], geo.col[v + 1], geo.col[v + 2]].map((x) => level(Math.max(0, Math.min(1, x))).toString(16).padStart(2, '0')).join('')
    }
    if (!byColor.has(key)) byColor.set(key, [])
    byColor.get(key).push(...tri)
  }
  return [...byColor].map(([color, idx]) => ({ color: color || null, idx }))
}

// An open tube or ring (the Speedway's canopy, rim and glass) the web draws from both sides: Roblox
// draws a mesh's front faces only, so from inside it vanished and left its posts and bulbs hanging
// in the air. Its faces again, turned the other way.
const openTube = (geo) => (geo.type === 'CylinderGeometry' || geo.type === 'ConeGeometry') && geo.params?.openEnded === true
function bothSides(geo, idx) {
  const n = geo.pos.length / 3
  return {
    pos: [...geo.pos, ...geo.pos],
    nrm: geo.nrm ? [...geo.nrm, ...geo.nrm.map((x) => -x)] : null,
    idx: [...idx, ...idx.map((_, j) => idx[j - (j % 3) + [0, 2, 1][j % 3]] + n)],
  }
}

// A car's mesh with each of its separate shapes simplified on its own (CAR).
// (Open edges stay put: shapes that meet edge to edge, a side and its arch, never part.)
function eachShape(tris, P) {
  const at = new Map(), own = new Int32Array(P.length / 3)
  for (let v = 0; v < own.length; v++) {
    const k = `${Math.round(P[v * 3] * 1e4)},${Math.round(P[v * 3 + 1] * 1e4)},${Math.round(P[v * 3 + 2] * 1e4)}`
    own[v] = at.get(k) ?? (at.set(k, at.size), at.size - 1)
  }
  const up = Int32Array.from({ length: at.size }, (_, i) => i)
  const root = (x) => { while (up[x] !== x) x = up[x] = up[up[x]]; return x }
  for (let i = 0; i < tris.length; i += 3) for (const j of [1, 2]) up[root(own[tris[i]])] = root(own[tris[i + j]])
  const shapes = new Map()
  for (let i = 0; i < tris.length; i += 3) {
    const r = root(own[tris[i]]), l = shapes.get(r)
    if (l) l.push(tris[i], tris[i + 1], tris[i + 2])
    else shapes.set(r, [tris[i], tris[i + 1], tris[i + 2]])
  }
  const out = []
  for (const list of shapes.values()) {
    if (list.length / 3 <= CAR.small) { for (const v of list) out.push(v); continue }
    const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity], to = new Map(), pos = []
    const idx = list.map((v) => {
      if (!to.has(v)) {
        to.set(v, to.size)
        for (let a = 0; a < 3; a++) { const x = P[v * 3 + a]; pos.push(x); lo[a] = Math.min(lo[a], x); hi[a] = Math.max(hi[a], x) }
      }
      return to.get(v)
    })
    const back = [...to.keys()], size = Math.max(...hi.map((h, a) => h - lo[a]))
    const [simple] = MeshoptSimplifier.simplify(new Uint32Array(idx), new Float32Array(pos), 3, Math.max(36, Math.floor((idx.length * (size < CAR.bit ? 0.1 : CAR.keep)) / 3) * 3), Math.min(CAR.most, size * CAR.own), ['ErrorAbsolute', 'LockBorder'])
    for (const v of simple) out.push(back[v])
  }
  return out
}

// The cars the traffic drives (client/WorldLife's pool, shared/ServiceFleet, shared/IslandTraffic): each
// also as it looks from far off, "far:<car>" (far.mjs).
const FAR = new Set('pip civic trail miata stallion rally camper hotshot ridgeback kitsune schoolbus shaggy scoops courier crusher bug woodie hauler cruiser buggy bandit lemans speedster keibox lowrider paddle stretch fireline tusker'.split(' '))
const isFar = (model) => model.kind === 'car' && (FAR.has(model.id) || model.id.startsWith('svc:'))

// (The driver's door and the car without it too, doors.mjs: thinned as scenery, their paint sank
// under the glass right behind it, and a dark patch came up on the limo as its door opened.)
const isCarBody = (model) => model.kind === 'car' || /^(door|shell):/.test(model.id)

const isScenery = (model) => model.kind === 'building' || /^(landmark|rescue):/.test(model.id) && model.id !== 'rescue:truck'

// Welds vertices that share a position and normal, drops unused ones, and simplifies dense
// meshes (unless keep: the far land's terrain, cut up by colour into loose facets that
// simplifying would punch holes in). Returns positions, normals and indices.
function cleanMesh(pos, nrm, idx, keep = false, car = false, scenery = false) {
  const map = new Map()
  const P = []
  const N = []
  const I = []
  const q = (x) => Math.round(x * 1e4)
  for (const v of idx) {
    const px = pos[v * 3], py = pos[v * 3 + 1], pz = pos[v * 3 + 2]
    const nx = nrm ? nrm[v * 3] : 0, ny = nrm ? nrm[v * 3 + 1] : 0, nz = nrm ? nrm[v * 3 + 2] : 0
    const k = `${q(px)},${q(py)},${q(pz)},${Math.round(nx * 100)},${Math.round(ny * 100)},${Math.round(nz * 100)}`
    let id = map.get(k)
    if (id === undefined) {
      id = P.length / 3
      map.set(k, id)
      P.push(px, py, pz)
      N.push(nx, ny, nz)
    }
    I.push(id)
  }
  // Drop triangles that collapsed to a line.
  const tris = []
  for (let i = 0; i < I.length; i += 3) if (I[i] !== I[i + 1] && I[i + 1] !== I[i + 2] && I[i] !== I[i + 2]) tris.push(I[i], I[i + 1], I[i + 2])
  let out = tris
  if (car && !keep) out = eachShape(tris, P)
  else if (tris.length / 3 > DENSE && !keep) {
    const lean = scenery && tris.length / 3 > LEAN.dense
    const [simple] = MeshoptSimplifier.simplify(new Uint32Array(tris), new Float32Array(P), 3, Math.max(DENSE * 3, Math.floor((tris.length * (lean ? LEAN.keep : KEEP)) / 3) * 3), lean ? LEAN.error : ERROR, [])
    out = Array.from(simple)
  }
  // Compact to the vertices still used.
  const remap = new Map()
  const P2 = [], N2 = [], I2 = []
  for (const v of out) {
    let id = remap.get(v)
    if (id === undefined) {
      id = P2.length / 3
      remap.set(v, id)
      P2.push(P[v * 3], P[v * 3 + 1], P[v * 3 + 2])
      N2.push(N[v * 3], N[v * 3 + 1], N[v * 3 + 2])
    }
    I2.push(id)
  }
  // Normals: keep the web game's, or work them out when the geometry had none.
  if (!nrm) {
    N2.fill(0)
    for (let i = 0; i < I2.length; i += 3) {
      const [a, b, c] = [I2[i], I2[i + 1], I2[i + 2]].map((x) => P2.slice(x * 3, x * 3 + 3))
      const u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], w = [c[0] - a[0], c[1] - a[1], c[2] - a[2]]
      const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
      for (const x of [I2[i], I2[i + 1], I2[i + 2]]) for (let k = 0; k < 3; k++) N2[x * 3 + k] += n[k]
    }
    for (let i = 0; i < N2.length; i += 3) {
      const l = Math.hypot(N2[i], N2[i + 1], N2[i + 2]) || 1
      N2[i] /= l; N2[i + 1] /= l; N2[i + 2] /= l
    }
  }
  return { pos: P2, nrm: N2, idx: I2 }
}

// Roblox can't make a part bigger than 2,048 studs on any side: a bigger one is quietly shrunk to
// fit, mesh and all. Over half the far land's patches measured 2,050 to 2,450 (a patch takes every
// triangle whose middle lies in it, and those reach past its edges), so Roblox drew them shrunk
// towards their middles and black gaps opened between them down the mountains (Kegan's screenshots,
// 2026-12-08 to 12-11). Every merged mesh is cut to at most PART_MAX on each side (see fit).
const PART_MAX = 2000
// The backing, sunk HULL_SINK into the land, may reach that far past its chunk.
const HULL_MAX = 2040
export const unfit = []

// A mesh (positions in studs) as one or more meshes no bigger than PART_MAX on any side: cut in two
// across its longest side, by each triangle's middle, until every piece fits.
function fit(m, max = PART_MAX) {
  const b = bounds(m.pos)
  const axis = b.s.indexOf(Math.max(...b.s))
  if (b.s[axis] <= max || m.idx.length <= 3) return [m]
  const mids = []
  for (let t = 0; t < m.idx.length; t += 3) mids.push((m.pos[m.idx[t] * 3 + axis] + m.pos[m.idx[t + 1] * 3 + axis] + m.pos[m.idx[t + 2] * 3 + axis]) / 3)
  let cut = b.c[axis]
  if (mids.every((x) => x < cut) || mids.every((x) => x >= cut)) cut = [...mids].sort((x, y) => x - y)[mids.length >> 1]
  // (Triangles all with one middle can't be parted: left as they are, and counted.)
  if (mids.every((x) => x < cut) || mids.every((x) => x >= cut)) {
    unfit.push(b.s.map(Math.round))
    return [m]
  }
  const halves = [{ pos: [], nrm: [], idx: [], ids: new Map() }, { pos: [], nrm: [], idx: [], ids: new Map() }]
  for (let t = 0, f = 0; t < m.idx.length; t += 3, f++) {
    const h = halves[mids[f] < cut ? 0 : 1]
    for (let j = 0; j < 3; j++) {
      const v = m.idx[t + j]
      let i = h.ids.get(v)
      if (i === undefined) {
        i = h.pos.length / 3
        h.ids.set(v, i)
        h.pos.push(m.pos[v * 3], m.pos[v * 3 + 1], m.pos[v * 3 + 2])
        h.nrm.push(m.nrm[v * 3], m.nrm[v * 3 + 1], m.nrm[v * 3 + 2])
      }
      h.idx.push(i)
    }
  }
  return halves.filter((h) => h.idx.length).flatMap((h) => fit({ pos: h.pos, nrm: h.nrm, idx: h.idx }, max))
}

function bounds(pos) {
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity]
  for (let i = 0; i < pos.length; i += 3) for (let k = 0; k < 3; k++) {
    lo[k] = Math.min(lo[k], pos[i + k])
    hi[k] = Math.max(hi[k], pos[i + k])
  }
  return { lo, hi, c: lo.map((l, k) => (l + hi[k]) / 2), s: lo.map((l, k) => hi[k] - l) }
}

// A minimal binary glTF: one mesh per node, named by the mesh's key, centred on the origin.
export function glb(meshes) {
  const chunks = []
  let offset = 0
  const views = [], accessors = [], gltfMeshes = [], nodes = []
  const push = (buf, target) => {
    const pad = (4 - (buf.byteLength % 4)) % 4
    views.push({ buffer: 0, byteOffset: offset, byteLength: buf.byteLength, target })
    chunks.push(Buffer.from(buf.buffer, buf.byteOffset, buf.byteLength), Buffer.alloc(pad))
    offset += buf.byteLength + pad
    return views.length - 1
  }
  for (const m of meshes) {
    const P = new Float32Array(m.pos), N = new Float32Array(m.nrm), I = new Uint32Array(m.idx)
    const b = bounds(m.pos)
    const pv = push(P, 34962), nv = push(N, 34962), iv = push(I, 34963)
    accessors.push({ bufferView: pv, componentType: 5126, count: P.length / 3, type: 'VEC3', min: b.lo, max: b.hi })
    accessors.push({ bufferView: nv, componentType: 5126, count: N.length / 3, type: 'VEC3' })
    accessors.push({ bufferView: iv, componentType: 5125, count: I.length, type: 'SCALAR' })
    const a = accessors.length - 3
    gltfMeshes.push({ name: m.key, primitives: [{ attributes: { POSITION: a, NORMAL: a + 1 }, indices: a + 2, material: 0 }] })
    nodes.push({ name: m.key, mesh: gltfMeshes.length - 1 })
  }
  const bin = Buffer.concat(chunks)
  const json = {
    asset: { version: '2.0', generator: 'cartopia-roblox tools/models' },
    scene: 0,
    scenes: [{ nodes: nodes.map((_, i) => i) }],
    nodes,
    meshes: gltfMeshes,
    materials: [{ name: 'White', pbrMetallicRoughness: { baseColorFactor: [1, 1, 1, 1], metallicFactor: 0, roughnessFactor: 1 } }],
    accessors,
    bufferViews: views,
    buffers: [{ byteLength: bin.length }],
  }
  let js = Buffer.from(JSON.stringify(json))
  js = Buffer.concat([js, Buffer.alloc((4 - (js.length % 4)) % 4, 0x20)])
  const header = Buffer.alloc(12)
  header.writeUInt32LE(0x46546c67, 0)
  header.writeUInt32LE(2, 4)
  header.writeUInt32LE(12 + 8 + js.length + 8 + bin.length, 8)
  const jh = Buffer.alloc(8)
  jh.writeUInt32LE(js.length, 0)
  jh.writeUInt32LE(0x4e4f534a, 4)
  const bh = Buffer.alloc(8)
  bh.writeUInt32LE(bin.length, 0)
  bh.writeUInt32LE(0x004e4942, 4)
  return Buffer.concat([header, jh, js, bh, bin])
}

// ---------------------------------------------------------------------------------------------
// Converting

// Whether a geometry's vertices are still the shape its parameters describe. The web game often
// clones a BoxGeometry or SphereGeometry and bakes a move or scale into its vertices (PropKit,
// merged parts); the clone keeps its type and parameters, so trust those only when the vertices agree.
const pristineCache = new WeakMap()
function pristine(geo) {
  if (pristineCache.has(geo)) return pristineCache.get(geo)
  const P = geo.params
  const want = {
    BoxGeometry: () => [P.width, P.height, P.depth],
    PlaneGeometry: () => [P.width, P.height, 0],
    CylinderGeometry: () => [2 * Math.max(P.radiusTop, P.radiusBottom), P.height, 2 * Math.max(P.radiusTop, P.radiusBottom)],
    CircleGeometry: () => [2 * P.radius, 2 * P.radius, 0],
    SphereGeometry: () => [2 * P.radius, 2 * P.radius, 2 * P.radius],
  }[geo.type]?.()
  let ok = false
  if (want && geo.pos.length) {
    const b = bounds(geo.pos)
    const big = Math.max(...want)
    // Round shapes with an odd number of sides fall a little short of their radius one way.
    const slack = geo.type === 'BoxGeometry' || geo.type === 'PlaneGeometry' ? 2e-3 : 0.04
    ok = b.c.every((c) => Math.abs(c) < 0.02 * big + 1e-4) && b.s.every((x, k) => Math.abs(x - want[k]) <= slack * big + 1e-4)
  }
  pristineCache.set(geo, ok)
  return ok
}

export function convert(data) {
  const { geos, models } = data
  lawn = { season: data.season ?? lawn.season, grass: data.grass ?? lawn.grass }
  const looks = []
  const lookIds = new Map()
  const lookId = (look, paint, building) => {
    const l = lookKey(look, paint, building)
    const k = JSON.stringify(l)
    if (!lookIds.has(k)) {
      lookIds.set(k, looks.length + 1)
      looks.push(l)
    }
    return lookIds.get(k)
  }
  // Meshes by key, the model that first used each, and a cache of cleaned geometry.
  const meshes = new Map()
  const cleaned = new Map()
  const stats = { parts: 0, meshes: 0, tris: 0, moved: 0, windows: 0, settled: 0 }

  const meshKey = (m) => createHash('sha1').update(new Float32Array(m.pos)).update(new Uint32Array(m.idx)).digest('hex').slice(0, 16)

  const out = {}
  const piecesToParts = {}
  const seasonHide = {}

  // A season-only piece ("season:<model>:<season>", export.test.tsx seasonPieces), which the
  // players' screens put on in its season. These add no meshes of their own, so nothing new has to
  // be uploaded: a shape another model already has (only its size differing, like the snow on a
  // pine's tiers, a smaller copy of the tier) is used again, and anything else becomes the nearest
  // plain part: a block for a box, a cylinder for a rod, a ball for the rest (snow, blossom).
  // (They come after every other model, so all the town's meshes are known by then.)
  let shapes = null
  const unit = (pos, size) => pos.map((x, k) => (size[k % 3] > 1e-9 ? x / size[k % 3] : 0))
  function sameShape(m) {
    if (!shapes) {
      shapes = new Map()
      for (const e of meshes.values()) {
        const k = `${e.pos.length}|${e.idx.length}`
        if (!shapes.has(k)) shapes.set(k, [])
        shapes.get(k).push({ e, n: unit(e.pos, e.size) })
      }
    }
    const want = unit(m.pos, m.size)
    for (const { e, n } of shapes.get(`${m.pos.length}|${m.idx.length}`) ?? []) {
      if (e.idx.every((x, j) => x === m.idx[j]) && n.every((x, j) => Math.abs(x - want[j]) < 2e-3)) return e.key
    }
    return null
  }
  function seasonPiece(geo, piece, T, add) {
    // A thin twig's place, rounded to four places, comes out a little skewed: square it up.
    T ??= squared(piece.m)
    if (!T || T.mirrored) return
    if (geo.type === 'BoxGeometry') return add('b', T.p, T.axes, [geo.params.width * T.s[0], geo.params.height * T.s[1], geo.params.depth * T.s[2]])
    const tris = trianglesOf(geo)
    if (tris.length !== 1) return
    const m = cleanMesh(geo.pos, geo.nrm, tris[0].idx)
    if (!m.idx.length) return
    const b = bounds(m.pos)
    for (let v = 0; v < m.pos.length; v += 3) for (let k = 0; k < 3; k++) m.pos[v + k] -= b.c[k]
    m.size = b.s
    const p = apply(piece.m, b.c)
    const size = b.s.map((x, k) => x * T.s[k])
    const key = sameShape(m)
    if (key) return add('m', p, T.axes, size, key)
    const [X, Y, Z] = T.axes
    if (geo.type === 'CylinderGeometry') return add('c', p, [Y, neg(X), Z], [size[1], size[0], size[2]])
    return add(near(size[0], size[1]) && near(size[1], size[2]) ? 's' : 'e', p, T.axes, size)
  }
  const loose = new Map()
  const scenery = new Set()
  const races = new Set()
  for (const model of models) {
    const merged = model.kind === 'scenery' || model.kind === 'race'
    if (merged) scenery.add(model.id)
    if (model.kind === 'race') races.add(model.id)
    // Countryside meshes are only uploaded merged (mergeScenery), so their pieces aren't kept.
    const keep = merged ? (m) => ((m.key ??= meshKey(m)), loose.set(m.key, m), m.key) : remember
    const name = model.kind === 'building' ? `${model.id}@${model.level ?? 1}${model.block ? `/${model.block}` : ''}` : model.id
    const paint = new Set(model.paint ?? [])
    // A car's mods, custom paint panels and Sparkplug Customs kits share one pack ("mod:<car>"), which the game loads only
    // when that car needs it.
    // (Its door, and the car with the door out of it, in one of their own: "door:<car>".)
    const packOwner = model.id.startsWith('door:') || model.id.startsWith('shell:') ? `door:${model.id.split(':')[1]}` : model.id.startsWith('mod:') || model.id.startsWith('panel:') || model.id.startsWith('kit:') ? `mod:${model.id.split(':')[1]}` : model.id.startsWith('bones:') ? 'bones' : model.id.startsWith('caves:') ? 'caves' : model.id.startsWith('dogs:') ? 'dogs' : model.id.startsWith('animals:') ? 'animals' : model.id.startsWith('nature:') ? 'nature' : model.id.startsWith('motor:') ? 'motor' : model.id.startsWith('nuggets:') ? 'nuggets' : model.id.startsWith('markers:') ? 'markers' : model.id.startsWith('avatar:') ? 'avatar' : model.id
    // (A dog's eye glints and claws are finer than that, and on nothing they could flicker against.)
    const thin = model.id.startsWith('dogs:') || model.id.startsWith('animals:') || model.id.startsWith('nature:') || model.id.startsWith('motor:') || model.id.startsWith('caves:') ? 0.005 : THIN
    const parts = []
    // Which parts (1-based, as Luau counts) each piece became, for the stock pieces a mod takes away.
    const partsOf = []
    model.pieces.forEach((piece, i) => {
      const from = parts.length
      convertPiece(piece, i)
      partsOf[i] = Array.from({ length: parts.length - from }, (_, k) => from + k + 1)
    })
    if (model.kind === 'car' || data.spinsOf?.[model.id] || model.id.startsWith('kit:') || model.id.startsWith('mod:') || model.id.startsWith('door:') || model.id.startsWith('shell:') || model.id.startsWith('panel:')) piecesToParts[model.id] = partsOf
    // Parts left out in some seasons (the oak's canopy in winter): part index -> those seasons.
    model.pieces.forEach((piece, i) => {
      if (piece.hide) for (const k of partsOf[i]) (seasonHide[name] ??= {})[k] = piece.hide.join(' ')
    })
    function convertPiece(piece, i) {
      const geo = geos[piece.g]
      // The web game stacks the strip's flat layers (ground, asphalt, paint) a hundredth of a unit
      // apart (layers.ts LAYER) and nudges paint forward in depth (decal). Roblox has no such nudge, and a
      // tenth of a stud flickers at a distance, so race venues spread those layers four times wider.
      // (Not the ground under it all, half a stud down: spread too it sat 2 studs under everything
      // that stands on it, and rocks and huts floated. client/VenueDress GROUND goes by it.)
      if (model.kind === 'race' && (geo.type === 'PlaneGeometry' || geo.type === 'CircleGeometry') && Math.abs(piece.m[13]) < RACE_LAYERS) {
        piece = { ...piece, m: piece.m.map((x, k) => (k === 13 && x > 0 ? x * 4 : x)) }
      }
      const T = decompose(piece.m)
      const P = geo.params
      const look = lookId(piece.look, paint.has(i), model.kind === 'building')
      const add = (kind, p, axes, size, extra) => {
        const q = quat(axes)
        parts.push([kind, ...p.map((x) => x * SCALE), ...q, ...size.map((x) => Math.max(thin, x * SCALE)), look, ...(extra ? [extra] : [])])
        stats.parts++
      }
      if (model.kind === 'season') return seasonPiece(geo, piece, T, add)
      // A race venue's sky dome (a sphere round the whole strip): Roblox draws its own sky and fog,
      // and a solid ball that size cast its shadow over the strip whenever the sun was low (Kegan's
      // dark Sunset Boardwalk at dusk, 2026-12-26). The camera sits inside it, so it's never seen.
      if (model.kind === 'race' && geo.type === 'SphereGeometry' && T && 2 * P.radius * Math.max(...T.s) * SCALE >= SKY_DOME) return
      // Small race pieces (anything but signs) go to the mesh merge whatever their shape.
      // (Main Street's lower towers stay parts of their own: client/VenueDress puts windows on them.)
      const box = geo.type === 'BoxGeometry' && T ? [P.width, P.height, P.depth].map((x, k) => x * T.s[k] * SCALE) : null
      const tower = model.kind === 'race' && /^race:(scene-)?main/.test(model.id) && box !== null && box[1] > 24 && box[0] > 14 && box[2] > 14
      const small = model.kind === 'race' && !piece.look.text && T && Math.max(...bounds(geo.pos).s.map((x, k) => x * T.s[k])) * SCALE < RACE_SMALL && !tower
      if (T && !T.mirrored && piece.group === undefined && pristine(geo) && !small) {
        const [X, Y, Z] = T.axes
        const [sx, sy, sz] = T.s
        const full = (start, length) => (start ?? 0) === 0 && near(length ?? Math.PI * 2, Math.PI * 2, 1e-3)
        if (geo.type === 'BoxGeometry') {
          // A thin pad lying on a sidewalk (the yellow tactile pads at crosswalks) stands a few
          // hundredths of a stud proud of the paving, which flickers against it in Roblox: it's
          // made PAD studs thick, its underside where it was.
          const h = P.height * sy
          if (model.id.startsWith('walk:') && Y[1] > 0.99 && h * SCALE < PAD && T.p[1] - h / 2 > 0.002) {
            const bottom = T.p[1] - h / 2
            return add('b', [T.p[0], bottom + PAD / SCALE / 2, T.p[2]], T.axes, [P.width * sx, PAD / SCALE, P.depth * sz])
          }
          return add('b', T.p, T.axes, [P.width * sx, h, P.depth * sz])
        }
        if (geo.type === 'PlaneGeometry') return add('b', T.p, T.axes, [P.width * sx, P.height * sy, 0])
        if (geo.type === 'CylinderGeometry' && near(P.radiusTop, P.radiusBottom) && !P.openEnded && P.radialSegments >= 12 && full(P.thetaStart, P.thetaLength) && near(sx, sz))
          return add('c', T.p, [Y, neg(X), Z], [P.height * sy, 2 * P.radiusTop * sx, 2 * P.radiusTop * sz])
        if (geo.type === 'CircleGeometry' && P.segments >= 12 && full(P.thetaStart, P.thetaLength) && near(sx, sy))
          return add('c', T.p, [Z, Y, neg(X)], [0, 2 * P.radius * sy, 2 * P.radius * sx])
        if (geo.type === 'SphereGeometry' && P.widthSegments >= 8 && full(P.phiStart, P.phiLength) && near(P.thetaStart ?? 0, 0, 1e-3) && near(P.thetaLength ?? Math.PI, Math.PI, 1e-3)) {
          const d = [2 * P.radius * sx, 2 * P.radius * sy, 2 * P.radius * sz]
          return add(near(sx, sy) && near(sy, sz) ? 's' : 'e', T.p, T.axes, d)
        }
      }
      // Anything else is a mesh. Cleaned geometry is shared by every piece that draws it.
      for (const sub of trianglesOf(geo, piece.group, model.id.startsWith('horizon:'), ownShade(model.id))) {
        const subLook = sub.color ? lookId({ ...piece.look, c: mul(piece.look.c, sub.color) }, paint.has(i), model.kind === 'building') : look
        const open = model.kind === 'building' && openTube(geo)
        const ck = `${piece.g}/${piece.group ?? 0}/${sub.color}${open ? '/both' : ''}`
        let m = cleaned.get(ck)
        if (!m) {
          const from = open ? bothSides(geo, sub.idx) : { pos: geo.pos, nrm: geo.nrm, idx: sub.idx }
          if (open && process.env.WALK_LOG) console.log('  open tube', model.id, look)
          m = cleanMesh(from.pos, from.nrm, from.idx, geo.simple || model.id.startsWith('horizon:') || model.id.startsWith('bones:') || model.id.startsWith('caves:') || model.id.startsWith('dogs:') || model.id.startsWith('animals:') || model.id.startsWith('nature:') || model.id.startsWith('motor:') || model.id.startsWith('nuggets:') || model.id.startsWith('markers:') || model.id.startsWith('avatar:'), isCarBody(model), isScenery(model))
          if (m.idx.length) {
            const b = bounds(m.pos)
            // Centre it: a MeshPart's position is the middle of its mesh.
            for (let v = 0; v < m.pos.length; v += 3) for (let k = 0; k < 3; k++) m.pos[v + k] -= b.c[k]
            m.center = b.c
            m.size = b.s
          }
          cleaned.set(ck, m)
        }
        if (!m.idx.length) continue
        if (T && !T.mirrored) {
          const key = keep(m, packOwner)
          add('m', apply(piece.m, m.center), T.axes, m.size.map((x, k) => x * T.s[k]), key)
        } else {
          // Skewed or mirrored: bake the transform into the vertices.
          const pos = []
          for (let v = 0; v < m.pos.length; v += 3) pos.push(...apply(piece.m, [m.pos[v] + m.center[0], m.pos[v + 1] + m.center[1], m.pos[v + 2] + m.center[2]]))
          const b = bounds(pos)
          for (let v = 0; v < pos.length; v += 3) for (let k = 0; k < 3; k++) pos[v + k] -= b.c[k]
          const flip = T?.mirrored
          const idx = flip ? m.idx.map((_, j, a) => a[j - (j % 3) + [0, 2, 1][j % 3]]) : m.idx
          const baked = cleanMesh(pos, null, idx, false, isCarBody(model), isScenery(model))
          baked.size = b.s
          const key = keep(baked, packOwner)
          add('m', b.c, [[1, 0, 0], [0, 1, 0], [0, 0, 1]], b.s, key)
        }
        // Look for vertex-coloured meshes: the last part takes the sub-mesh's colour.
        if (sub.color) parts[parts.length - 1][11] = subLook
      }
    }
    if (model.kind === 'building') {
      // (Textures a flat colour loses: a finish banner's squares, a helipad's H.)
      const drawnWith = (tex) => model.pieces.flatMap((piece, i) => (piece.look.tex === tex ? partsOf[i].map((k) => parts[k - 1]) : []))
      const chequered = drawnWith('checkerTex'), pads = drawnWith('helipadTex')
      const vehicles = new Set(model.pieces.flatMap((piece, i) => (piece.vehicle ? partsOf[i].map((k) => parts[k - 1]) : [])))
      model.pieces.forEach((piece, i) => {
        if (piece.vehicle) for (const k of partsOf[i]) parts[k - 1][13] = piece.vehicle
      })
      if (model.block) widenSigns(parts, looks)
      const r = polishBuilding(parts, model.lot?.map((x) => x * SCALE), looks, lookId(WINDOW_FRAME, false, true), lookId(WINDOW_GLASS, false, true), model.id.startsWith('carwash') ? 3 : 0, chequered, vehicles)
      if (chequered.length) chequer(parts, chequered, lookId({ c: '#212121', o: 1 }, false, true))
      const worded = (text) => parts.filter((p) => p[0] === 'b' && looks[p[11] - 1].text?.text === text)
      const pumps = worded('8.88')
      if (pumps.length) {
        const words = looks[pumps[0][11] - 1].text
        const flat = (c, text) => lookId({ c, o: 1, text }, false, true)
        pumpFaces(parts, pumps, { white: flat('#fafafa'), band: flat('#e53935'), holster: flat('#37474f'), screen: flat('#1c262b', { ...words, bg: '1C262B' }) })
      }
      for (const s of worded('SHOWROOM')) frameSign(parts, s, lookId({ c: '#d32f2f', o: 1 }, false, true))
      mendBuilding(model, parts, looks, (c, text) => lookId({ c, o: 1, text }, false, true))
      if (pads.length) markPads(parts, pads, lookId({ c: '#fafafa', o: 1 }, false, true))
      stats.moved += r.moved
      stats.windows += r.windows
      stats.settled += r.settled
      if (process.env.WALK_LOG && (r.moved || r.windows || r.signs)) console.log(`${name}: ${r.moved} moved, ${r.windows} windows, ${r.signs} signs`)
    } else if (model.id.startsWith('landmark:')) {
      stats.settled += settleFaces(parts, looks)
    } else if (model.kind === 'race') {
      // The finish line and the flag waved over it are chequers too: they were a plain white strip and
      // a grey board.
      const chequered = model.pieces.flatMap((piece, i) => (piece.look.tex === 'checkerTex' ? partsOf[i].map((k) => parts[k - 1]) : []))
      const white = lookId({ c: '#fafafa', o: 1 }, false, true)
      for (const p of chequered) p.splice(0, p.length, 'b', ...p.slice(1, 11), white)
      if (chequered.length) chequer(parts, chequered, lookId({ c: '#212121', o: 1 }, false, true))
    }
    if (isFar(model)) {
      out[`far:${name}`] = farCar(parts, meshes, looks).map((g) => {
        const m = cleanMesh(g.pos, null, g.idx, true), b = bounds(m.pos)
        m.pos = m.pos.map((x, i) => (x - b.c[i % 3]) / SCALE)
        m.size = b.s.map((x) => x / SCALE)
        return ['m', ...b.c, 0, 0, 0, 1, ...b.s.map((x) => Math.max(THIN, x)), lookId({ c: g.color, o: 1, mat: g.material }, g.paint, false), remember(m, `far:${name}`)]
      })
    }
    out[name] = scenery.has(model.id) ? mergeScenery(model.kind === 'race' ? cutLong(parts) : parts, model.id, model.bare) : parts
  }

  // Blocks longer than a Roblox part can be, cut into equal lengths along their long sides.
  function cutLong(parts) {
    const out = []
    for (const p of parts) {
      const size = p.slice(8, 11)
      const n = size.map((x) => Math.ceil(x / LONGEST))
      if (p[0] !== 'b' || n.every((k) => k === 1)) {
        out.push(p)
        continue
      }
      const [qx, qy, qz, qw] = p.slice(4, 8)
      // The block's own axes, from its rotation.
      const axes = [
        [1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy + qz * qw), 2 * (qx * qz - qy * qw)],
        [2 * (qx * qy - qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz + qx * qw)],
        [2 * (qx * qz + qy * qw), 2 * (qy * qz - qx * qw), 1 - 2 * (qx * qx + qy * qy)],
      ]
      const piece = size.map((x, k) => x / n[k])
      for (let i = 0; i < n[0]; i++) for (let j = 0; j < n[1]; j++) for (let k = 0; k < n[2]; k++) {
        const off = [i, j, k].map((t, a) => (t + 0.5) * piece[a] - size[a] / 2)
        const at = [0, 1, 2].map((c) => p[1 + c] + axes[0][c] * off[0] + axes[1][c] * off[1] + axes[2][c] * off[2])
        out.push([p[0], ...at, qx, qy, qz, qw, ...piece, ...p.slice(11)])
      }
    }
    return out
  }

  // The far land's rounded looks (as mergeScenery rounds them), each mapped to the most-used look
  // of the same kind within HORIZON_NEAR of its colour, weighing each look by its triangles.
  function nearLooks(parts) {
    const rounded = (id) => {
      const l = looks[id - 1]
      const q = '#' + [1, 3, 5].map((i) => Math.min(255, Math.round(parseInt(l.color.slice(i, i + 2), 16) / HORIZON_SHADE) * HORIZON_SHADE).toString(16).padStart(2, '0')).join('')
      const key = JSON.stringify({ ...l, color: q })
      return lookIds.get(key) ?? (looks.push({ ...l, color: q }), lookIds.set(key, looks.length), looks.length)
    }
    const weight = new Map()
    for (const p of parts) {
      if (p[0] !== 'm') continue
      const id = rounded(p[11])
      const m = loose.get(p[12])
      weight.set(id, (weight.get(id) ?? 0) + (m ? m.idx.length / 3 : 1))
    }
    const rgb = (id) => [1, 3, 5].map((i) => parseInt(looks[id - 1].color.slice(i, i + 2), 16))
    const kind = (id) => JSON.stringify({ ...looks[id - 1], color: null })
    const reps = []
    const map = new Map()
    for (const [id] of [...weight].sort((a, b) => b[1] - a[1])) {
      const c = rgb(id)
      const rep = reps.find((r) => r.kind === kind(id) && Math.hypot(...r.c.map((x, k) => x - c[k])) <= HORIZON_NEAR)
      if (rep) map.set(id, rep.id)
      else reps.push({ id, c, kind: kind(id) })
    }
    return map
  }

  // The countryside is thousands of small meshes (trees, tufts, crops). Drawn one part each it
  // would cost the frame rate, so its meshes are baked together: one mesh per patch of ground and
  // look, up to MERGE_TRIS triangles each. Blocks and other plain parts stay as they are.
  // bare: an oblong ({ x0, z0, ax, az, cx, cz, s0, s1, c } in studs: a corner, the directions along
  // and across it, and how far each way) where the far land gets no backing (see regroup).
  function mergeScenery(parts, owner, bare) {
    const out = []
    const groups = new Map()
    // (The far trees are horizon pieces, but whole meshes a square each: no patches, no backing.)
    const horizon = owner.startsWith('horizon:') && owner !== LANDTREES
    const near = horizon && owner !== LANDSCAPE ? nearLooks(parts) : null
    for (const p of parts) {
      if (p[0] !== 'm') {
        out.push(p)
        continue
      }
      // Close shades (a tree's tint varies a few percent) share a look, so they merge too.
      const l = looks[p[11] - 1]
      // (Sculpted race scenery's few colours are kept exactly: the road's wear is in small steps.)
      const shade = owner.startsWith('horizon:') ? ownShade(owner) : owner.startsWith('race:kart-') || STRIP.test(owner) ? 1 : MERGE_SHADE
      const q = '#' + [1, 3, 5].map((i) => Math.min(255, Math.round(parseInt(l.color.slice(i, i + 2), 16) / shade) * shade).toString(16).padStart(2, '0')).join('')
      const look = lookIds.get(JSON.stringify({ ...l, color: q })) ?? (looks.push({ ...l, color: q }), lookIds.set(JSON.stringify({ ...l, color: q }), looks.length), looks.length)
      p[11] = near?.get(look) ?? look
      const chunk = owner === LANDTREES ? TREE_CHUNK : owner.startsWith('horizon:') ? HORIZON_CHUNK : MERGE_CHUNK
      const strip = STRIP.test(owner)
      const k = strip ? `${Math.floor(p[1] / STRIP_CHUNK + 0.5)},${Math.floor(p[3] / STRIP_CHUNK)}/${look}` : `${Math.floor(p[1] / chunk)},${Math.floor(p[3] / chunk)}/${look}`
      if (!groups.has(k)) groups.set(k, [])
      groups.get(k).push(p)
    }
    // The far land's pieces are huge (the terrain is one mesh, split only by colour), so its
    // triangles are sorted into patches one by one; elsewhere a piece goes whole to its patch.
    const hulls = horizon ? new Map() : null
    for (const list of horizon ? regroup(groups, hulls, owner === LANDSCAPE, bare) : groups.values()) {
      let pos = [], nrm = [], idx = []
      const flush = () => {
        if (!idx.length) return
        for (const piece of fit({ pos, nrm, idx })) {
          const b = bounds(piece.pos)
          const P = piece.pos.map((x, i) => (x - b.c[i % 3]) / SCALE)
          const m = { pos: P, nrm: piece.nrm, idx: piece.idx, size: b.s.map((x) => x / SCALE) }
          const key = remember(m, owner)
          out.push(['m', ...b.c, 0, 0, 0, 1, ...b.s.map((x) => Math.max(THIN, x)), list[0][11], key])
        }
        pos = []; nrm = []; idx = []
      }
      for (const p of list) {
        const m = p.world ?? placed(p)
        if (idx.length / 3 + m.idx.length / 3 > MERGE_TRIS) flush()
        const base = pos.length / 3
        pos.push(...m.pos)
        nrm.push(...m.nrm)
        for (const i of m.idx) idx.push(base + i)
      }
      flush()
    }
    if (hulls) for (const h of hulls.values()) out.push(...hull(h, owner))
    return out
  }

  // The backing for one chunk of the far land (see HULL_CHUNK): parts to draw.
  function hull(h, owner) {
    // Weld: corners within a tenth of a stud are one vertex.
    const ids = new Map()
    let pos = []
    const idx = []
    const vert = (v) => {
      const k = v.map((x) => Math.round(x * 10)).join(',')
      let id = ids.get(k)
      if (id === undefined) {
        id = pos.length / 3
        ids.set(k, id)
        pos.push(...v)
      }
      return id
    }
    for (const tri of h.tris) {
      const [a, b, c] = tri.map(vert)
      if (a !== b && b !== c && a !== c) idx.push(a, b, c)
    }
    if (!idx.length) return []
    // Simplified (edges along the chunk's border kept, so neighbouring chunks still meet).
    let out = idx
    const target = Math.min(MERGE_TRIS, Math.max(1, Math.floor(idx.length / 3 / 4))) * 3
    const [simple] = MeshoptSimplifier.simplify(new Uint32Array(idx), new Float32Array(pos), 3, target, HULL_ERROR, ['ErrorAbsolute'])
    if (simple.length) out = Array.from(simple)
    if (out.length / 3 > MERGE_TRIS) return []
    // Smooth normals (by area), then sunk in along them.
    const nrm = new Array(pos.length).fill(0)
    for (let t = 0; t < out.length; t += 3) {
      const [a, b, c] = [out[t], out[t + 1], out[t + 2]].map((i) => pos.slice(i * 3, i * 3 + 3))
      const e1 = b.map((x, k) => x - a[k]), e2 = c.map((x, k) => x - a[k])
      const n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]
      for (const i of [out[t], out[t + 1], out[t + 2]]) for (let k = 0; k < 3; k++) nrm[i * 3 + k] += n[k]
    }
    const remap = new Map()
    const P = [], N = [], I = []
    for (const v of out) {
      let id = remap.get(v)
      if (id === undefined) {
        id = P.length / 3
        remap.set(v, id)
        const n = nrm.slice(v * 3, v * 3 + 3)
        const l = Math.hypot(...n) || 1
        const u = n.map((x) => x / l)
        P.push(...[0, 1, 2].map((k) => pos[v * 3 + k] - u[k] * HULL_SINK))
        N.push(...u)
      }
      I.push(id)
    }
    // One colour: the chunk's looks averaged by area, as a look of the most-used one's kind.
    if (!h.colour.size) for (const tri of h.tris.slice(0, 1)) h.colour.set(h.firstLook, 1)
    let total = 0, top = null, best = -1
    const sum = [0, 0, 0]
    for (const [look, area] of h.colour) {
      const c = [1, 3, 5].map((i) => parseInt(looks[look - 1].color.slice(i, i + 2), 16))
      for (let k = 0; k < 3; k++) sum[k] += c[k] * area
      total += area
      if (area > best) (best = area), (top = look)
    }
    const l = looks[top - 1]
    const color = '#' + sum.map((x) => Math.min(255, Math.round(x / (total || 1) / HORIZON_SHADE) * HORIZON_SHADE).toString(16).padStart(2, '0')).join('')
    const lk = JSON.stringify({ ...l, color })
    const look = lookIds.get(lk) ?? (looks.push({ ...l, color }), lookIds.set(lk, looks.length), looks.length)
    // (Packed apart, as "horizon:hull": the game leaves these at Roblox's own detail.)
    // (Sunk along its normals it can reach a little past its chunk; anything past Roblox's limit is
    // cut, long triangles first.)
    const whole = { pos: P, nrm: N, idx: I }
    return (Math.max(...bounds(P).s) <= HULL_MAX ? [whole] : fit(split(whole), HULL_MAX)).map((piece) => {
      const b = bounds(piece.pos)
      const m = { pos: piece.pos.map((x, i) => (x - b.c[i % 3]) / SCALE), nrm: piece.nrm, idx: piece.idx, size: b.s.map((x) => x / SCALE) }
      const key = remember(m, 'horizon:hull')
      return ['m', ...b.c, 0, 0, 0, 1, ...b.s.map((x) => Math.max(THIN, x)), look, key]
    })
  }

  // A merged piece's mesh moved into place: positions in studs, as the patch holds them.
  function placed(p) {
    const m = loose.get(p[12])
    const [x, y, z, qx, qy, qz, qw] = p.slice(1, 8)
    const k = [0, 1, 2].map((i) => (m.size[i] > 1e-6 ? p[8 + i] / (m.size[i] * SCALE) : 1))
    const rot = (v) => {
      // v' = q v q*
      const tx = 2 * (qy * v[2] - qz * v[1]), ty = 2 * (qz * v[0] - qx * v[2]), tz = 2 * (qx * v[1] - qy * v[0])
      return [v[0] + qw * tx + (qy * tz - qz * ty), v[1] + qw * ty + (qz * tx - qx * tz), v[2] + qw * tz + (qx * ty - qy * tx)]
    }
    const pos = [], nrm = []
    for (let v = 0; v < m.pos.length; v += 3) {
      const w = rot([m.pos[v] * SCALE * k[0], m.pos[v + 1] * SCALE * k[1], m.pos[v + 2] * SCALE * k[2]])
      pos.push(w[0] + x, w[1] + y, w[2] + z)
      const n = rot([m.nrm[v] / k[0], m.nrm[v + 1] / k[1], m.nrm[v + 2] / k[2]])
      const l = Math.hypot(n[0], n[1], n[2]) || 1
      nrm.push(n[0] / l, n[1] / l, n[2] / l)
    }
    return { pos, nrm, idx: m.idx }
  }

  // Cuts triangles longer than a patch in half, longest side first, until none is (the lake is
  // one ring of triangles 13,000 studs long).
  function split(m) {
    const pos = [], nrm = [], idx = []
    const v = (i) => [m.pos.slice(i * 3, i * 3 + 3), m.nrm.slice(i * 3, i * 3 + 3)]
    const put = (tri) => {
      const d = [0, 1, 2].map((j) => Math.hypot(...tri[j][0].map((x, k) => x - tri[(j + 1) % 3][0][k])))
      const j = d.indexOf(Math.max(...d))
      if (d[j] <= 450) {
        for (const [p, n] of tri) {
          idx.push(pos.length / 3)
          pos.push(...p)
          nrm.push(...n)
        }
        return
      }
      const a = tri[j], b = tri[(j + 1) % 3], c = tri[(j + 2) % 3]
      const mid = [a[0].map((x, k) => (x + b[0][k]) / 2), a[1].map((x, k) => (x + b[1][k]) / 2)]
      put([a, mid, c])
      put([mid, b, c])
    }
    for (let t = 0; t < m.idx.length; t += 3) put([v(m.idx[t]), v(m.idx[t + 1]), v(m.idx[t + 2])])
    return { pos, nrm, idx }
  }

  // A mesh's surface area (studs²).
  function area(m) {
    let a = 0
    for (let t = 0; t < m.idx.length; t += 3) {
      const [p, q, r] = [0, 1, 2].map((j) => m.pos.slice(m.idx[t + j] * 3, m.idx[t + j] * 3 + 3))
      const e1 = q.map((x, k) => x - p[k]), e2 = r.map((x, k) => x - p[k])
      a += Math.hypot(e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]) / 2
    }
    return a
  }

  // Cuts triangles where they cross the patch grid (every HORIZON_CHUNK studs on each axis; the
  // backing's chunks lie on the same lines), so no patch reaches past its own cube and every one
  // stays inside Roblox's largest part (see PART_MAX).
  function clip(m) {
    const pos = [], nrm = [], idx = []
    const lerp = (a, b, t) => [a[0].map((x, k) => x + (b[0][k] - x) * t), a[1].map((x, k) => x + (b[1][k] - x) * t)]
    // Splits a polygon (corners [pos, nrm]) by the plane axis = c into the parts below and above.
    // A corner lying on the line belongs to both: the web land has rows of corners exactly on the
    // grid (x = 0 and z = 0), and a triangle with one corner there and the rest below once ended up
    // with two corners below and one above, too few for either, and was dropped. Those dropped
    // triangles (and the backing made from them) were the jagged cracks down the mountains, each
    // with one straight side along a grid line (Kegan's screenshots, 2026-12-14).
    const cut = (poly, axis, c) => {
      if (poly.every((v) => v[0][axis] === c)) return [poly]
      const lo = [], hi = []
      for (let i = 0; i < poly.length; i++) {
        const a = poly[i], b = poly[(i + 1) % poly.length]
        const da = a[0][axis] - c, db = b[0][axis] - c
        if (da < 0) lo.push(a)
        else if (da > 0) hi.push(a)
        else {
          lo.push(a)
          hi.push(a)
        }
        if ((da < 0 && db > 0) || (da > 0 && db < 0)) {
          const x = lerp(a, b, da / (da - db))
          lo.push(x)
          hi.push(x)
        }
      }
      return [lo, hi].filter((q) => q.length >= 3)
    }
    const put = (poly) => {
      for (let i = 1; i + 1 < poly.length; i++)
        for (const [p, n] of [poly[0], poly[i], poly[i + 1]]) {
          idx.push(pos.length / 3)
          pos.push(...p)
          nrm.push(...n)
        }
    }
    for (let t = 0; t < m.idx.length; t += 3) {
      let polys = [[0, 1, 2].map((j) => [m.pos.slice(m.idx[t + j] * 3, m.idx[t + j] * 3 + 3), m.nrm.slice(m.idx[t + j] * 3, m.idx[t + j] * 3 + 3)])]
      for (let axis = 0; axis < 3; axis++) {
        const next = []
        for (const poly of polys) {
          const vals = poly.map((v) => v[0][axis])
          const lo = Math.floor(Math.min(...vals) / HORIZON_CHUNK), hi = Math.floor(Math.max(...vals) / HORIZON_CHUNK)
          let rest = [poly]
          for (let g = lo + 1; g <= hi; g++) {
            const c = g * HORIZON_CHUNK
            const more = []
            for (const q of rest) {
              const parts = cut(q, axis, c)
              // (The part below this line is done; the rest may cross the next.)
              for (const part of parts) (part.every((v) => v[0][axis] <= c) ? next : more).push(part)
            }
            rest = more
          }
          next.push(...rest)
        }
        polys = next
      }
      for (const poly of polys) put(poly)
    }
    // (Cutting never loses land: a dropped triangle is a hole the sky shows through.)
    const lost = Math.abs(area(m) - area({ pos, idx })) / Math.max(area(m), 1)
    if (lost > 1e-6) throw new Error(`far land: clipping lost ${(lost * 100).toFixed(4)}% of a piece's area`)
    return { pos, nrm, idx }
  }

  // The far land's groups again, each triangle in the patch (a cube, mountains being tall) its middle lies in. Each patch's
  // triangles come back as pieces of their own (world set), at most MERGE_TRIS a piece.
  // groundOnly (the countryside's far copy, which has Velora's suburb houses, roadside shops and
  // pines standing on it): only the ground's gentler faces go into the backing. Walls and the
  // pines' tiers, welded in and simplified, became spikes and pale diamonds pushed sideways by the
  // sink, standing up through the real shops and trees; their roofs alone stay islands, sunk away.
  // bare (see mergeScenery): no backing for the triangles whose middle lies in it. Over the Hollow
  // Peak Tunnel (tools/landfar/tunnel.luau) the far copy is lowered under the tunnel's road with
  // the true mountain drawn again over it; the mountain's backing, sunk 30 studs, stood in the
  // tunnel.
  function* regroup(groups, hulls, groundOnly = false, bare = null) {
    const inBare = (tri) => {
      if (!bare) return false
      const x = (tri[0][0] + tri[1][0] + tri[2][0]) / 3 - bare.x0, z = (tri[0][2] + tri[1][2] + tri[2][2]) / 3 - bare.z0
      const s = x * bare.ax + z * bare.az, c = x * bare.cx + z * bare.cz
      return s >= bare.s0 && s <= bare.s1 && Math.abs(c) <= bare.c
    }
    const patches = new Map()
    for (const list of groups.values()) {
      for (const p of list) {
        const m = clip(split(placed(p)))
        for (let t = 0; t < m.idx.length; t += 3) {
          const tri0 = hulls && [0, 1, 2].map((j) => m.pos.slice(m.idx[t + j] * 3, m.idx[t + j] * 3 + 3))
          if (hulls && (!groundOnly || upFacing(tri0) >= HULL_GROUND_UP) && !inBare(tri0)) {
            const tri = tri0
            const hk = [0, 2].map((k) => Math.floor((tri[0][k] + tri[1][k] + tri[2][k]) / 3 / HULL_CHUNK)).join(',')
            let h = hulls.get(hk)
            if (!h) hulls.set(hk, (h = { tris: [], colour: new Map(), firstLook: p[11] }))
            h.tris.push(tri)
            const e1 = tri[1].map((x, k) => x - tri[0][k]), e2 = tri[2].map((x, k) => x - tri[0][k])
            const area = Math.hypot(e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]) / 2
            // (Its colour from the land, not the sea lying flat under it at -14 studs.)
            if (tri.some((v) => v[1] > -10)) h.colour.set(p[11], (h.colour.get(p[11]) ?? 0) + area)
          }
          const c = [0, 1, 2].map((k) => Math.floor((m.pos[m.idx[t] * 3 + k] + m.pos[m.idx[t + 1] * 3 + k] + m.pos[m.idx[t + 2] * 3 + k]) / 3 / HORIZON_CHUNK))
          const key = `${c.join(',')}/${p[11]}`
          let into = patches.get(key)
          if (!into) patches.set(key, (into = { look: p[11], pos: [], nrm: [], idx: [] }))
          for (let j = 0; j < 3; j++) {
            const v = m.idx[t + j]
            into.idx.push(into.pos.length / 3)
            into.pos.push(m.pos[v * 3], m.pos[v * 3 + 1], m.pos[v * 3 + 2])
            into.nrm.push(m.nrm[v * 3], m.nrm[v * 3 + 1], m.nrm[v * 3 + 2])
          }
        }
      }
    }
    weld([...patches.values()])
    for (const d of patches.values()) {
      const piece = []
      piece[11] = d.look
      piece.world = { pos: d.pos, nrm: d.nrm, idx: d.idx }
      yield [piece]
    }
  }

  // The far land's patches welded, each one surface rather than every triangle an island of its
  // own: Roblox draws far meshes simplified, and dropped those islands whole, leaving black holes
  // and slivers down the mountains. Corners at one spot share one vertex and one normal, averaged
  // (by area) over every patch's faces meeting there within LAND_CREASE degrees, so the hills shade
  // softly instead of facet by facet, and neighbouring patches and colours shade alike where they
  // meet. Folds sharper than that (a tree's cone, a building's corner) stay sharp.
  function weld(list) {
    const at = (x) => Math.round(x * 20)
    const keyOf = (pos, v) => `${at(pos[v * 3])},${at(pos[v * 3 + 1])},${at(pos[v * 3 + 2])}`
    const faces = new Map()
    const face = (pos, a, b, c) => {
      const e1 = [0, 1, 2].map((k) => pos[b * 3 + k] - pos[a * 3 + k]), e2 = [0, 1, 2].map((k) => pos[c * 3 + k] - pos[a * 3 + k])
      return [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]
    }
    for (const d of list) for (let t = 0; t < d.idx.length; t += 3) {
      const tri = [d.idx[t], d.idx[t + 1], d.idx[t + 2]]
      const n = face(d.pos, ...tri)
      if (!Math.hypot(...n)) continue
      for (const v of tri) {
        const k = keyOf(d.pos, v)
        let f = faces.get(k)
        if (!f) faces.set(k, (f = []))
        f.push(n)
      }
    }
    const crease = Math.cos((LAND_CREASE * Math.PI) / 180)
    for (const d of list) {
      const pos = [], nrm = [], idx = [], ids = new Map()
      for (let t = 0; t < d.idx.length; t += 3) {
        const tri = [d.idx[t], d.idx[t + 1], d.idx[t + 2]]
        const n = face(d.pos, ...tri)
        const l = Math.hypot(...n)
        if (!l) continue
        const u = n.map((x) => x / l)
        const corners = tri.map((v) => {
          const k = keyOf(d.pos, v)
          const sum = [0, 0, 0]
          for (const f of faces.get(k)) {
            const fl = Math.hypot(...f)
            if ((f[0] * u[0] + f[1] * u[1] + f[2] * u[2]) / fl >= crease) for (let j = 0; j < 3; j++) sum[j] += f[j]
          }
          const sl = Math.hypot(...sum) || 1
          const w = sum.map((x) => x / sl)
          const id = `${k}|${w.map((x) => Math.round(x * 40)).join(',')}`
          let i = ids.get(id)
          if (i === undefined) {
            i = pos.length / 3
            ids.set(id, i)
            pos.push(d.pos[v * 3], d.pos[v * 3 + 1], d.pos[v * 3 + 2])
            nrm.push(...w)
          }
          return i
        })
        if (corners[0] !== corners[1] && corners[1] !== corners[2] && corners[0] !== corners[2]) idx.push(...corners)
      }
      d.pos = pos
      d.nrm = nrm
      d.idx = idx
    }
  }

  function remember(m, owner) {
    m.key ??= meshKey(m)
    if (!meshes.has(m.key)) {
      meshes.set(m.key, { key: m.key, owner, pos: m.pos, nrm: m.nrm, idx: m.idx, size: m.size })
      stats.meshes++
      stats.tris += m.idx.length / 3
    } else if (/^(mod|door):/.test(meshes.get(m.key).owner) && !/^(mod|door):/.test(owner)) {
      // A shape a car's mod used first (another car's rims mod drawing the same rim) that a car or
      // building also uses as its own: it goes in the eager packs. Left in the mod's lazy pack, 25
      // cars' stock rims only loaded once that other car's mods were wanted, and the game drew a
      // stand-in box inside each tyre (a flat grey disc with corners poking out; Kegan, 2026-12-14).
      meshes.get(m.key).owner = owner
    }
    return m.key
  }

  // The season the models were drawn in, and its ground colours, for the town's grass.
  const ground = { season: data.season ?? 'summer', grass: data.grass ?? '#7cc54e', meadow: data.ground ?? '#5aa83a' }
  // Where each car wears a hat: place and turn in studs, and how much the hat is scaled.
  const hatSpots = {}
  for (const [id, m] of Object.entries(data.hatSpots ?? {})) {
    const T = decompose(m)
    if (T && !T.mirrored) hatSpots[id] = [...T.p.map((x) => x * SCALE), ...quat(T.axes), T.s[1]]
  }
  // Mods: the stock car parts each one takes away, every car's stock wheel parts, and how far
  // each stance moves a car's body (studs).
  const toParts = (car, list) => list.flatMap((i) => piecesToParts[car]?.[i] ?? [])
  const modDrops = {}
  for (const [car, byMod] of Object.entries(data.modDrops ?? {}))
    for (const [mod, list] of Object.entries(byMod)) (modDrops[car] ??= {})[mod] = toParts(car, list)
  // (A lofted car's mods: their own parts that are the car redrawn.)
  const modRedraws = {}
  for (const [car, byMod] of Object.entries(data.modRedraws ?? {}))
    for (const [mod, list] of Object.entries(byMod)) (modRedraws[car] ??= {})[mod] = toParts(`mod:${car}:${mod}`, list)
  const wheels = {}
  for (const [car, list] of Object.entries(data.wheelsOf ?? {})) wheels[car] = toParts(car, list)
  const brakes = {}
  for (const [car, list] of Object.entries(data.brakesOf ?? {})) brakes[car] = toParts(car, list)
  const exhausts = {}
  for (const [car, byMod] of Object.entries(data.exhaustsOf ?? {})) exhausts[car] = Object.fromEntries(Object.entries(byMod).map(([mod, tips]) => [mod, exhaustText(tips, SCALE)]))
  const rims = {}
  for (const [car, list] of Object.entries(data.rimsOf ?? {})) rims[car] = toParts(car, list)
  const panelDrops = {}
  for (const [car, list] of Object.entries(data.panelDrops ?? {})) panelDrops[car] = toParts(car, list)
  // Doors: where each hangs (studs), the car's parts it's cut from, and for each part of the door and
  // of the car without it, the car's part it's a piece of (0: the lining, a colour of its own).
  const doors = {}
  for (const [key, d] of Object.entries(data.doorsOf ?? {})) {
    // (Which car's it is, when that isn't its own name: a second door of the same car. And which way each piece of a pair swings.)
    const car = d.car ?? key
    const from = (id, list) => list.flatMap((i, k) => toParts(id, [k]).map(() => (i < 0 ? 0 : toParts(car, [i])[0] ?? 0)))
    // (And of a car in custom paint, by panel and the part of that.)
    const zoned = (id, list) => list.flatMap(([zone, k], n) => toParts(id, [n]).map(() => [zone, toParts(`panel:${car}:${zone}`, [k])[0] ?? 0]))
    const panels = d.panels && { cut: d.panels.cut.map(([zone, k]) => [zone, toParts(`panel:${car}:${zone}`, [k])[0] ?? 0]), door: zoned(`door:${car}:panels`, d.panels.door), shell: zoned(`shell:${car}:panels`, d.panels.shell) }
    doors[key] = { ...(car !== key && { car }), ...(d.leaves && { leaves: d.leaves.flatMap((way, k) => toParts(`door:${key}`, [k]).map(() => way)) }), panels, lid: d.lid, side: d.side, hinge: d.hinge.map((x) => x * SCALE), back: d.back * SCALE, cut: toParts(car, d.cut), door: from(`door:${key}`, d.door), shell: from(`shell:${key}`, d.shell) }
  }
  const climbs = {}
  for (const [car, c] of Object.entries(data.climbsOf ?? {})) climbs[car] = { side: c.side, out: c.out * SCALE, up: c.up * SCALE }
  const trim = {}
  for (const [car, byKind] of Object.entries(data.trimOf ?? {}))
    for (const [kind, list] of Object.entries(byKind)) (trim[car] ??= {})[kind] = toParts(car, list)
  // A fly-over's turning parts: the point and axis they turn about (studs) and how fast.
  const spins = {}
  for (const [id, list] of Object.entries(data.spinsOf ?? {}))
    spins[id] = list.map((s) => ({ at: s.at.map((x) => x * SCALE), axis: s.axis, speed: s.speed, parts: toParts(id, s.pieces) }))
  const stance = {}
  for (const [car, byMod] of Object.entries(data.stanceOf ?? {}))
    for (const [mod, rise] of Object.entries(byMod)) (stance[car] ??= {})[mod] = rise * SCALE
  // Where each car's driver sits (tools/interiors), in studs from the car's middle on the ground.
  const cabins = {}
  for (const [id, c] of Object.entries(data.cabins ?? {})) {
    cabins[id] = { hip: c.hip.map((x) => x * SCALE), back: c.back, wheel: c.wheel.map((x) => x * SCALE), tilt: c.tilt, rim: c.rim * SCALE, pedals: c.pedals.map((x) => x * SCALE), roof: c.roof * SCALE }
  }
  // Each car's windshield and rear window (tools/models/panes.mjs), in studs; how far the strip falls back is a slope.
  const glass = {}
  for (const [id, p] of Object.entries(data.panes ?? {}))
    glass[id] = Object.fromEntries(Object.entries(p).map(([end, list]) => [end, list.map((x, n) => (n === list.length - 1 ? x : x * SCALE))]))
  // Each car's turn signals (tools/models/signals.mjs), in studs.
  const blinks = {}
  for (const [id, s] of Object.entries(data.signals ?? {}))
    blinks[id] = Object.fromEntries(Object.entries(s).map(([end, list]) => [end, list.map((x, n) => (n === 5 ? x : x * SCALE))]))
  return { models: out, panes: glass, signals: blinks, scenery, races, looks, meshes, stats, ground, seasonHide, hatSpots, cabins, modDrops, modRedraws, wheels, brakes, exhausts, rims, panelDrops, trim, doors, climbs, stance, spins, townSizes: data.townSizes ?? {}, turbines: (data.turbines ?? []).map(([x, y, z, yaw, tint]) => [x * SCALE, y * SCALE, z * SCALE, yaw, tint]), city: (data.city ?? []).map(([x, y, z, w, h, d, yaw, c]) => [x * SCALE, y * SCALE, z * SCALE, w * SCALE, h * SCALE, d * SCALE, yaw, c]), textures: [...(data.textures ?? []), ...skinTextures(), ...propTextures()] }
}

// The game's own prop pictures (tools/models/props: the Catacombs' stacked bone ends), as textures
// to upload: props.json lists each one's key and how many studs one picture covers.
function propTextures() {
  const dir = join(HERE, 'props')
  if (!existsSync(join(dir, 'props.json'))) return []
  mkdirSync(TEX_DIR, { recursive: true })
  return JSON.parse(readFileSync(join(dir, 'props.json'), 'utf8')).map((t) => {
    const data = readFileSync(join(dir, t.file))
    const name = `${t.file.replace(/\.png$/, '')}-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
    copyFileSync(join(dir, t.file), join(TEX_DIR, `${name}.png`))
    return { key: t.key, name, file: `${name}.png`, span: t.studs / SCALE }
  })
}

// The car skins baked by skins.mjs (kept in tools/models/skins/), as textures to upload: each
// skin's base ("skin_<n>") and its glow at each moment ("skinglow_<n>", "skinglow2_<n>", ..., with
// how deep under the paint the glow lies and the time between moments), and each skin's picker
// swatch ("skinswatch_<id>"), named by their content.
function skinTextures() {
  const dir = join(HERE, 'skins')
  if (!existsSync(join(dir, 'skins.json'))) return []
  const { span, step, skins, swatches = [] } = JSON.parse(readFileSync(join(dir, 'skins.json'), 'utf8'))
  mkdirSync(TEX_DIR, { recursive: true })
  const out = []
  const add = (key, file, extra = {}) => {
    const data = readFileSync(join(dir, file))
    const name = `${file.replace(/\.png$/, '')}-${createHash('sha1').update(data).digest('hex').slice(0, 16)}`
    copyFileSync(join(dir, file), join(TEX_DIR, `${name}.png`))
    out.push({ key, name, file: `${name}.png`, span, ...extra })
  }
  for (const s of skins) {
    add(`skin_${s.n}`, s.base)
    s.glows.forEach((file, k) => add(k === 0 ? `skinglow_${s.n}` : `skinglow${k + 1}_${s.n}`, file, { ...(s.depth ? { depth: s.depth } : {}), ...(step ? { step } : {}) }))
  }
  for (const w of swatches) add(`skinswatch_${w.id}`, w.file)
  return out
}

function mul(a, b) {
  const p = (s) => [1, 3, 5].map((i) => parseInt(s.slice(i, i + 2), 16) / 255)
  const [x, y] = [p(a), p(b)]
  return '#' + x.map((v, i) => Math.round(v * y[i] * 255).toString(16).padStart(2, '0')).join('')
}

// ---------------------------------------------------------------------------------------------
// Writing

const num = (x) => {
  const r = Math.round(x * 1000) / 1000
  return Object.is(r, -0) ? '0' : String(r)
}
const str = (s) => JSON.stringify(s)

// Meshes are uploaded as .glb packs. A car's mods (loaded when it needs them), the far land and the
// race venues (loaded later) keep a pack per model; everything else a new server loads at once is
// shared out into a few bigger packs per kind (buildings and cars, stripes, hats, ...), since each
// pack is a separate load and hundreds of small ones kept a new server's first players waiting.
// A model always lands in the same pack (picked by a hash of its name), so changing one model
// uploads only its own pack again.
const PACK_AIM = 40000 // triangles a shared pack is sized for
const ownPack = (owner) => /^(mod|door|horizon|race):/.test(owner)
export function packs(meshes) {
  const byOwner = new Map()
  for (const m of meshes.values()) {
    if (!byOwner.has(m.owner)) byOwner.set(m.owner, [])
    byOwner.get(m.owner).push(m)
  }
  const trisOf = (list) => list.reduce((n, m) => n + m.idx.length / 3, 0)
  // The kind of a model: what its name starts with ("stripe:hotshot" -> stripe), or "model".
  const kindOf = (owner) => (owner.includes(':') ? owner.split(':')[0] : 'model')
  const kindTris = new Map()
  for (const [owner, all] of byOwner) {
    if (!ownPack(owner)) kindTris.set(kindOf(owner), (kindTris.get(kindOf(owner)) ?? 0) + trisOf(all))
  }
  const groups = new Map()
  for (const [owner, all] of byOwner) {
    let group = owner
    // (Big models, the countryside's, fill packs of their own.)
    if (!ownPack(owner) && trisOf(all) < PACK_AIM / 2) {
      const kind = kindOf(owner)
      const count = Math.max(1, Math.ceil(kindTris.get(kind) / PACK_AIM))
      const pick = parseInt(createHash('sha1').update(owner).digest('hex').slice(0, 8), 16) % count
      group = `${kind}-${pick + 1}`
    }
    if (!groups.has(group)) groups.set(group, [])
    groups.get(group).push(...all)
  }
  const out = []
  for (const [owner, all] of groups) {
    all.sort((a, b) => (a.key < b.key ? -1 : 1))
    // Big ones are split so no upload gets too large.
    let list = [], tris = 0
    const flush = () => {
      if (!list.length) return
      const hash = createHash('sha1').update(list.map((m) => m.key).join(',')).digest('hex').slice(0, 16)
      // (A hat's colours, "hat:cap|#d32f2f,#fafafa", don't belong in a file name.)
      out.push({ name: `${owner.replace(/[|#]/g, '_')}-${hash}`, owner, meshes: list })
      list = []
      tris = 0
    }
    for (const m of all) {
      if (tris + m.idx.length / 3 > PACK_TRIS) flush()
      list.push(m)
      tris += m.idx.length / 3
    }
    flush()
  }
  return out
}

function write(result) {
  const { models, scenery, races, looks, meshes } = result
  mkdirSync(OUT_DIR, { recursive: true })
  rmSync(GLB_DIR, { recursive: true, force: true })
  mkdirSync(GLB_DIR, { recursive: true })
  const assets = existsSync(ASSETS) ? JSON.parse(readFileSync(ASSETS, 'utf8')) : {}
  // The image inside each uploaded texture decal, where tools/models/resolve-images.mjs found it.
  const IMAGES = join(HERE, 'images.json')
  const images = existsSync(IMAGES) ? JSON.parse(readFileSync(IMAGES, 'utf8')) : {}
  const imageOf = (decal) => (decal ? images[decal] ?? decal : 0)

  const header = (what) => `-- GENERATED by tools/models/build.mjs from the web game's 3D models. Don't edit by hand.\n-- ${what}\n`
  let cat = header('Every building (id@level) and car (id): its parts, from the web game\'s own models.') + `
-- A part is { kind, x, y, z, qx, qy, qz, qw, sx, sy, sz, look, mesh? } in studs, relative to the
-- model's middle on the ground. kind: "b" block, "c" cylinder (along X), "s" ball, "e" squashed
-- ball, "m" mesh (mesh = its key in Meshes; a part of a parked car has that car's number after it). look indexes LOOKS.
local Catalog = {}

Catalog.SCALE = ${SCALE}

-- The season the web game drew these in (trees, leaves and lawn follow it), and its grass colours:
-- grass on the town's own land, meadow beyond it.
Catalog.SEASON = ${str(result.ground.season)}
Catalog.GRASS = ${str(result.ground.grass)}
Catalog.MEADOW = ${str(result.ground.meadow)}

-- The web game's ground textures (textures.ts), uploaded as images: the lawn on the town's land and
-- the meadow past it, and the custom paint patterns (pattern_<id>). span = studs one image covers;
-- image = 0 until upload.mjs uploads it.
Catalog.TEXTURES = {
${(result.textures ?? []).map((t) => `\t${t.key} = { image = ${imageOf(assets[`texture:${t.name}`])}, span = ${num(t.span * SCALE)}, name = ${str(t.name)}${t.depth ? `, depth = ${num(t.depth * SCALE)}` : ''}${t.step ? `, step = ${num(t.step)}` : ''} },\n`).join('')}}

Catalog.LOOKS = {
`
  for (const l of looks) {
    cat += `\t{ color = ${str(l.color)}, transparency = ${num(l.transparency)}, material = ${str(l.material)}`
    if (l.paint) cat += ', paint = true'
    if (l.glass) cat += `, glass = { ${num(l.glass[0])}, ${num(l.glass[1])} }`
    if (l.club) cat += ', club = true'
    // (A piece client/LandmarkLife moves: what it's part of, and where that stands.)
    if (l.live) cat += `, live = ${str(l.live)}`
    if (l.text) cat += `, text = { text = ${str(l.text.text)}, fg = ${str(l.text.fg)}, bg = ${str(l.text.bg)} }`
    cat += ' },\n'
  }
  // which: 'town' (Catalog), 'scenery' (the countryside) or 'race' (the race venues).
  // A building's levels above 1 and its merged blocks ("id@level/2x1x1") go to the server, one
  // module per building (LEVELS_DIR): only TownView draws them. (Not the Speedway's levels: the
  // players' own screens put its crowd on its stands.)
  const grownOf = (name) => {
    const m = /^(.+)@(\d+)(\/.+)?$/.exec(name)
    return m && (+m[2] > 1 || m[3]) && m[1] !== 'stadium' ? m[1] : null
  }
  const modelList = (which, only) => {
    let s = ''
    for (const [name, parts] of Object.entries(models)) {
      const grown = grownOf(name)
      if ((races.has(name) ? 'race' : scenery.has(name) ? 'scenery' : grown ? 'level' : 'town') !== which) continue
      if (only && grown !== only) continue
      s += `\t[${str(name)}] = {\n`
      for (const p of parts) s += `\t\t{ ${str(p[0])}, ${p.slice(1, 11).map(num).join(', ')}, ${p[11]}${p[12] ? `, ${str(p[12])}` : p[13] ? ', false' : ''}${p[13] ? `, ${p[13]}` : ''} },\n`
      s += '\t},\n'
    }
    return s
  }
  cat += '}\n\n-- Where each car\'s driver sits (tools/interiors), in studs from the car\'s middle on the ground: the\n-- seat\'s hip point, the seat back\'s lean, the steering wheel\'s middle, tilt and radius, the pedals,\n-- and the room over the hips up to the roof.\n-- (Plain Luau, which runs the tests, has no Vector3: a stand-in there, so the file still loads.)\nlocal V3: any = if Vector3 then Vector3.new else function(x: number, y: number, z: number)\n\treturn { X = x, Y = y, Z = z }\nend\nCatalog.CABINS = {\n'
  const v3 = (v) => `V3(${v.map(num).join(', ')})`
  for (const [id, c] of Object.entries(result.cabins ?? {})) cat += `\t[${str(id)}] = { hip = ${v3(c.hip)}, back = ${num(c.back)}, wheel = ${v3(c.wheel)}, tilt = ${num(c.tilt)}, rim = ${num(c.rim)}, pedals = ${v3(c.pedals)}, roof = ${num(c.roof)} },\n`
  cat += '}\n\n-- Where each car wears a hat ("hat:<id>" models): { x, y, z, qx, qy, qz, qw, scale } from the car\'s\n-- middle on the ground, in studs.\nCatalog.HAT_SPOTS = {\n'
  for (const [id, s] of Object.entries(result.hatSpots ?? {})) cat += `\t[${str(id)}] = { ${s.map(num).join(', ')} },\n`
  const lists = (o) => Object.entries(o).map(([k, v]) => `[${str(k)}] = { ${v.map(num).join(', ')} }`).join(', ')
  cat += '}\n\n-- Mods ("mod:<car>:<mod>" models): the car\'s own parts (indices into its MODELS entry) each mod\n-- takes away, by car then mod (a kit:<base>:... model\'s by slot).\nCatalog.MOD_DROPS = {\n'
  for (const [car, byMod] of Object.entries(result.modDrops ?? {})) cat += `\t[${str(car)}] = { ${lists(byMod)} },\n`
  cat += '}\n\n-- The cars whose mods hold only what they add (what a mod takes away is cut out into parts of its\n-- own): each mod\'s parts that are the car redrawn all the same, by car then mod.\nCatalog.MOD_REDRAWS = {\n'
  for (const [car, byMod] of Object.entries(result.modRedraws ?? {})) cat += `\t[${str(car)}] = { ${lists(byMod)} },\n`
  cat += '}\n\n-- Each car\'s stock wheel parts (tyres and rims), which a set of rims replaces.\nCatalog.WHEELS = {\n'
  for (const [car, list] of Object.entries(result.wheels ?? {})) cat += `\t[${str(car)}] = { ${list.map(num).join(', ')} },\n`
  cat += '}\n\n-- Each car\'s brakes, seen through its wheels (tools/models/brakes.mjs): they go where the wheels stand, not\n-- up and down with the body.\nCatalog.BRAKES = {\n'
  for (const [car, list] of Object.entries(result.brakes ?? {})) cat += `\t[${str(car)}] = { ${list.map(num).join(', ')} },\n`
  cat += '}\n\n-- Each car\'s windshield and rear window (tools/models/panes.mjs), for the rain that runs over them\n-- (client/RainGlass says what the numbers are), in studs from the car\'s middle on the ground.\nCatalog.PANES = {\n'
  for (const [car, p] of Object.entries(result.panes ?? {})) cat += `\t[${str(car)}] = { ${lists(p)} },\n`
  cat += '}\n\n-- Each car\'s turn signals (tools/models/signals.mjs, client/CarSignals): the lit patch on its tail lamp and\n-- its headlight on the +x side: middle x y z, width, height, 1 if it\'s round. In studs from the car\'s\n-- middle on the ground.\nCatalog.SIGNALS = {\n'
  for (const [car, p] of Object.entries(result.signals ?? {})) cat += `\t[${str(car)}] = { ${lists(p)} },\n`
  cat += exhaustBlock(result.exhausts)
  cat += '}\n\n-- Each car\'s stock rims (custom paint colours them).\nCatalog.RIMS = {\n'
  for (const [car, list] of Object.entries(result.rims ?? {})) cat += `\t[${str(car)}] = { ${list.map(num).join(', ')} },\n`
  cat += '}\n\n-- The car parts its custom paint panels ("panel:<car>:<hood|doors|roof|body>" models) take the\n-- place of: its paint.\nCatalog.PANEL_DROPS = {\n'
  for (const [car, list] of Object.entries(result.panelDrops ?? {})) cat += `\t[${str(car)}] = { ${list.map(num).join(', ')} },\n`
  cat += '}\n\n-- Each car\'s trim parts (game/trim.ts): its glass (tint), headlights and door handles.\nCatalog.TRIM = {\n'
  for (const [car, byKind] of Object.entries(result.trim ?? {})) cat += `\t[${str(car)}] = { ${lists(byKind)} },\n`
  cat += '}\n\n-- Each car\'s door on the driver\'s side (tools/models/doors.mjs, client/CarDoor): the side it\'s on, where\n-- its hinge stands and how far back it reaches (studs), the car\'s parts it\'s cut from, and the one of\n-- those that each part of "door:<car>" and "shell:<car>" is a piece of (0: the lining). `panels`: the same\n-- for a car in custom paint, its paint in panels ("door:<car>:panels"): { panel, part of it }.\nCatalog.DOORS = {\n'
  for (const [car, d] of Object.entries(result.doors ?? {}))
    cat += `\t[${str(car)}] = {${d.car ? ` car = ${str(d.car)},` : ''} side = ${d.side},${d.lid ? ' lid = true,' : ''}${d.leaves ? ` leaves = { ${d.leaves.join(', ')} },` : ''} hinge = V3(${d.hinge.map(num).join(', ')}), back = ${num(d.back)}, cut = { ${d.cut.join(', ')} }, door = { ${d.door.join(', ')} }, shell = { ${d.shell.join(', ')} }${d.panels ? `, panels = { ${['cut', 'door', 'shell'].map((k) => `${k} = { ${d.panels[k].map(([z, i]) => `{ ${str(z)}, ${i} }`).join(', ')} }`).join(', ')} }` : ''} },\n`
  cat += '}\n\n-- The cars climbed into over the side (shared/Climb): which side, how far out the car reaches there from\n-- its middle and how high it stands, in studs.\nCatalog.CLIMBS = {\n'
  for (const [car, c] of Object.entries(result.climbs ?? {})) cat += `\t[${str(car)}] = { side = ${c.side}, out = ${num(c.out)}, up = ${num(c.up)} },\n`
  cat += '}\n\n-- Each fly-over\'s turning parts (rotors, props, FlyByModels.tsx): the point and axis they turn\n-- about from the model\'s middle, in studs, radians a second, and the parts (indices into MODELS).\nCatalog.SPINS = {\n'
  for (const [id, list] of Object.entries(result.spins ?? {}))
    cat += `\t[${str(id)}] = {\n${list.map((s) => `\t\t{ at = { ${s.at.map(num).join(', ')} }, axis = { ${s.axis.map(num).join(', ')} }, speed = ${num(s.speed)}, parts = { ${s.parts.map(num).join(', ')} } },\n`).join('')}\t},\n`
  cat += '}\n\n-- How far each stance mod moves a car\'s body up (or down), in studs.\nCatalog.STANCE = {\n'
  for (const [car, byMod] of Object.entries(result.stance ?? {})) cat += `\t[${str(car)}] = { ${Object.entries(byMod).map(([k, v]) => `${k} = ${num(v)}`).join(', ')} },\n`
  cat += '}\n\n-- Each car in town traffic (townCarSize.ts): { length, width } in web units, and the scale it\'s\n-- drawn at.\nCatalog.TOWN_SIZE = {\n'
  for (const [car, v] of Object.entries(result.townSizes ?? {})) cat += `\t[${str(car)}] = { ${v.map(num).join(', ')} },\n`
  cat += '}\n\n-- Parts the web game leaves out in some seasons (an oak\'s canopy in winter, its fallen leaves\n-- outside the fall): by model, part index (into MODELS) -> those seasons, space-separated.\n-- client/SeasonLook hides them then, and puts on "season:<model>:<season>", what that season adds.\nCatalog.SEASON_HIDE = {\n'
  for (const [name, byPart] of Object.entries(result.seasonHide ?? {}))
    cat += `\t[${str(name)}] = { ${Object.entries(byPart).map(([k, v]) => `[${k}] = ${str(v)}`).join(', ')} },\n`
  cat += '}\n\nCatalog.MODELS = {\n' + modelList('town') + '}\n\nreturn Catalog\n'
  writeFileSync(join(OUT_DIR, 'Catalog.luau'), cat)
  // Each building's grown levels (server/Levels/<id>.luau), loaded by TownView when a town has one.
  rmSync(LEVELS_DIR, { recursive: true, force: true })
  mkdirSync(LEVELS_DIR, { recursive: true })
  for (const id of new Set(Object.keys(models).map(grownOf).filter(Boolean))) {
    writeFileSync(join(LEVELS_DIR, `${id}.luau`), header(`${id} at the levels where its design changes (id@level) and merged (id@level/<block scale>), as Catalog.MODELS (parts and looks alike).`) + 'return {\n' + modelList('level', id) + '}\n')
  }
  // The countryside, apart so the town's own models stay quick to load. Parts are in studs from
  // the middle of the town (not of the model), in the same form as Catalog's, with its LOOKS.
  const sc = header('The countryside round the town (Outskirts.tsx): the forest ring with its farm and lake, and each plot\'s wild meadow ("wilds:x,z").') + `local Scenery = {}

Scenery.MODELS = {
` + modelList('scenery') + `}

-- The far land's wind turbines (Horizon.tsx WindFarm), whose rotors client/Horizon spins: the
-- middle of each rotor in studs from the middle of the town, its heading, and its tint (0-1).
Scenery.TURBINES = {
${(result.turbines ?? []).map((t) => `\t{ ${t.map(num).join(', ')} },\n`).join('')}}

-- The far city's towers (Horizon.tsx City), which client/Horizon builds with lit windows: the middle
-- of each box in studs from the middle of the town, its width, height and depth, heading and colour.
Scenery.CITY = {
${(result.city ?? []).map((t) => `\t{ ${t.slice(0, 7).map(num).join(', ')}, ${str(t[7])} },\n`).join('')}}

return Scenery
`
  writeFileSync(join(OUT_DIR, 'Scenery.luau'), sc)
  // The drag strip at each race venue, in studs from the start line's middle: "race:<venue>", and
  // "race:<venue>:far", the horizon, drawn round the camera (it rides along with it); the sculpted
  // ones are "race:scene-<venue>".
  const rs = header('The drag strip and its scenery at each race venue (RaceScene.tsx, RaceVenues.tsx, Skyline.tsx).') + `local RaceScenery = {}

RaceScenery.MODELS = {
` + modelList('race') + '}\n\nreturn RaceScenery\n'
  writeFileSync(join(OUT_DIR, 'RaceScenery.luau'), rs)

  const list = packs(meshes)
  let mesh = header('Each mesh: the Roblox asset (a model of MeshParts named by key) it was uploaded in, and its size in studs.') + `-- asset = 0 until tools/models/upload.mjs uploads its pack; the game draws a box in its place until then.\n-- lazy: in a car's mod pack, loaded only when a car needs it (Builder.loadFor).\n-- late: the far land's, loaded after everything else (Builder.loadLate), so towns don't wait for it.
local Meshes = {}

Meshes.MESHES = {
`
  for (const pk of list) {
    const asset = assets[pk.name] ?? 0
    writeFileSync(join(GLB_DIR, `${pk.name}.glb`), glb(pk.meshes))
    const lazy = /^(mod|door):/.test(pk.owner) ? ', lazy = true' : pk.owner === 'horizon:hull' ? ', late = true, hull = true' : pk.owner.startsWith('horizon:') || pk.owner === 'dogs' || pk.owner === 'animals' || pk.owner === 'motor' || pk.owner === 'nuggets' ? ', late = true' : ''
    for (const m of pk.meshes) mesh += `\t[${str(m.key)}] = { asset = ${asset}, size = Vector3.new(${m.size.map((x) => num(x * SCALE)).join(', ')})${lazy} },\n`
  }
  mesh += '}\n\nreturn Meshes\n'
  writeFileSync(join(OUT_DIR, 'Meshes.luau'), mesh)
  // Every mesh's geometry, for the preview tools (tools/emulate/render.mjs), but the web's plain drag
  // strips' own: previews draw the sculpted ones, and one string holds 512 MB at most. (Only previews
  // read it, so the workflows go without, and a build too big for it warns instead of stopping the publish.)
  if (!process.env.CI) {
    const seen = new Set()
    for (const [name, parts] of Object.entries(models)) if (!VENUE.test(name)) for (const p of parts) if (p[12]) seen.add(p[12])
    const all = {}
    for (const m of meshes.values()) if (seen.has(m.key) || !VENUE.test(m.owner)) all[m.key] = { pos: m.pos.map((x) => Math.round(x * 1e4) / 1e4), idx: m.idx, size: m.size }
    try {
      writeFileSync(join(ROOT, 'build/meshes.json'), JSON.stringify(all))
    } catch (e) {
      console.warn(`build/meshes.json (previews only) not written: ${e.message}`)
    }
  }
  // The textures for upload.mjs to upload.
  mkdirSync(TEX_DIR, { recursive: true })
  writeFileSync(join(TEX_DIR, 'list.json'), JSON.stringify((result.textures ?? []).map((t) => ({ name: t.name, file: t.file })), null, 1))
  writeFileSync(join(GLB_DIR, 'packs.json'), JSON.stringify(list.map((p) => ({ name: p.name, file: `${p.name}.glb`, meshes: p.meshes.length, keys: p.meshes.map((m) => m.key) })), null, 1))
  return list
}

// Puts the ids in assets.json (and images.json) into the converted files as they stand: what write()
// would write now, without converting every model again after an upload.
function putIds() {
  const read = (f) => (existsSync(f) ? JSON.parse(readFileSync(f, 'utf8')) : {})
  const assets = read(ASSETS), images = read(join(HERE, 'images.json'))
  const idOf = new Map(JSON.parse(readFileSync(join(GLB_DIR, 'packs.json'), 'utf8')).flatMap((p) => p.keys.map((k) => [k, assets[p.name] ?? 0])))
  const patch = (file, line, id) => writeFileSync(file, readFileSync(file, 'utf8').replace(line, (whole, a, key, b, old, c) => a + key + b + id(key) + c))
  let missing = 0
  patch(join(OUT_DIR, 'Meshes.luau'), /^(\t\[")([^"]+)("\] = \{ asset = )(\d+)(,)/gm, (key) => {
    if (!idOf.has(key)) throw new Error(`Meshes.luau's ${key} is in no pack (build/meshes/packs.json)`)
    if (!idOf.get(key)) missing++
    return idOf.get(key)
  })
  let cat = readFileSync(join(OUT_DIR, 'Catalog.luau'), 'utf8')
  const from = cat.indexOf('Catalog.TEXTURES = {\n'), to = cat.indexOf('\n}\n', from)
  const block = cat.slice(from, to).replace(/(\{ image = )\d+(,.*? name = "([^"]+)")/g, (whole, a, b, name) => {
    const decal = assets[`texture:${name}`]
    return a + (decal ? images[decal] ?? decal : 0) + b
  })
  cat = cat.slice(0, from) + block + cat.slice(to)
  writeFileSync(join(OUT_DIR, 'Catalog.luau'), cat)
  console.log(`ids put in${missing ? `; ${missing} meshes not uploaded yet` : ''}`)
}

// The converted files, kept in build/made/<key>/ while nothing they're made from changes: the drawn
// models (parts.mjs) and everything in tools/models but the ids, which putIds puts in afterwards.
// Only for the publish and the checks (CI): it leaves out build/meshes.json, which previews need.
const MADE = join(ROOT, 'build/made')
const SHAPES = join(ROOT, 'src/shared/CarShape.luau')
// (Of Models only what write() makes: the folder holds hand-written code too, and an older copy of
// that put back took a merged change out of the game, 2026-12-29.)
const WRITTEN = ['Catalog', 'Meshes', 'Scenery', 'RaceScenery'].map((n) => `${n}.luau`)
const KEPT = [...WRITTEN.map((f) => [join(OUT_DIR, f), `Models/${f}`]), [LEVELS_DIR, 'Levels'], [GLB_DIR, 'meshes'], [TEX_DIR, 'textures'], [SHAPES, 'CarShape.luau']]
function madeKey(web) {
  const h = createHash('sha256').update(setKey(web, exportEnv()))
  const add = (f) => h.update(relative(ROOT, f)).update('\0').update(readFileSync(f)).update('\0')
  const walk = (dir) => {
    for (const e of readdirSync(dir, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
      if (['node_modules', 'assets.json', 'images.json'].includes(e.name)) continue
      if (e.isDirectory()) walk(join(dir, e.name))
      else add(join(dir, e.name))
    }
  }
  walk(HERE)
  add(join(ROOT, 'tools/carshape/shape.mjs'))
  return h.digest('hex').slice(0, 20)
}
function keepMade(dir) {
  rmSync(MADE, { recursive: true, force: true })
  mkdirSync(`${dir}.tmp`, { recursive: true })
  for (const [from, name] of KEPT) cpSync(from, join(`${dir}.tmp`, name), { recursive: true })
  renameSync(`${dir}.tmp`, dir)
}
function useMade(dir) {
  // (Cars whose outline is only in the repo's own file stay in it, as when it's written afresh.)
  const theirs = join(MADE, 'CarShape-before.luau')
  copyFileSync(SHAPES, theirs)
  for (const [to, name] of KEPT) {
    rmSync(to, { recursive: true, force: true })
    cpSync(join(dir, name), to, { recursive: true })
  }
  execFileSync(process.execPath, [join(ROOT, 'tools/carshape/keep.mjs'), theirs], { stdio: 'inherit' })
  putIds()
}

// ---------------------------------------------------------------------------------------------

// Reads the export: the models, and their shapes from the file beside it, one per line (too many
// for one JSON string). Older exports carry the shapes inline.
// Where each car's exhaust pipes open, as Catalog.luau has it.
export function exhaustBlock(exhausts) {
  let s = '}\n\n-- Where each car\'s exhaust pipes open (tools/models/exhausts.mjs), stock and with each exhaust mod on,\n-- for client/Exhaust: read with shared/ExhaustPops.tips. "": no pipe to be seen.\nCatalog.EXHAUSTS = {\n'
  for (const [car, byMod] of Object.entries(exhausts ?? {})) s += `\t[${JSON.stringify(car)}] = { ${Object.entries(byMod).map(([k, v]) => `${k} = ${JSON.stringify(v)}`).join(', ')} },\n`
  return s
}

export function loadModels(file) {
  const data = typeof file === 'string' ? JSON.parse(readFileSync(file, 'utf8')) : file
  if (!data.geos && data.geosFile) {
    const buf = readFileSync(join(dirname(file), data.geosFile))
    data.geos = []
    for (let at = 0; at < buf.length; ) {
      let end = buf.indexOf(10, at)
      if (end < 0) end = buf.length
      if (end > at) data.geos.push(JSON.parse(buf.toString('utf8', at, end)))
      at = end + 1
    }
  }
  addBones(data)
  addCaves(data)
  addDogs(data)
  addAnimals(data)
  addNature(data)
  addMotor(data)
  addNuggets(data)
  addMarkers(data)
  addAvatars(data)
  tuckWells(data)
  freeBrakes(data)
  data.panes = panes(data)
  data.signals = signals(data)
  findExhausts(data)
  addKartCircuits(data)
  addStrips(data)
  parkCars(data, trianglesOf, mul)
  cutDoors(data)
  return data
}

// The Catacombs' bone models (tools/models/props/bones.mjs, Roblox only, not drawn by the web
// game): each "bones:<name>" one mesh in studs, its dark insides told apart by vertex colour (so
// they come out as a second, dark mesh), all in one pack. Kept exactly as modelled (already
// simplified there).
const BONE_DARK = [0.16, 0.11, 0.07]
export function addBones(data) {
  const file = join(HERE, 'props/bones.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('bones:'))) return
  for (const b of JSON.parse(readFileSync(file, 'utf8'))) addSculpt(data, `bones:${b.name}`, b.subs, (key) => (key === 'dark' ? BONE_DARK : [1, 1, 1]))
}

// The rough things of Frostfall Cavern and the sewer under Velora (tools/models/props/caves.mjs, Roblox
// only): each "caves:<name>" one white mesh, given its colour by the piece that draws it.
export function addCaves(data) {
  const file = join(HERE, 'props/caves.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('caves:'))) return
  for (const a of JSON.parse(readFileSync(file, 'utf8'))) addSculpt(data, `caves:${a.name}`, { m: a.meshes[0] }, () => [1, 1, 1])
}

// The townspeople's dogs (tools/models/props/dogs.mjs, Roblox only): each "dogs:<breed>:<piece>" a
// mesh per colour of its coat, told apart by code colours client/Dogs swaps for the dog's own.
export function addDogs(data) {
  const file = join(HERE, 'props/dogs.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('dogs:'))) return
  for (const d of JSON.parse(readFileSync(file, 'utf8'))) for (const p of d.pieces) addSculpt(data, `dogs:${d.name}:${p.name}`, p.subs, (key) => DOG_ROLES[key])
}

// The other animals (tools/models/props/animals.mjs, Roblox only): each "animals:<kind>:<part>:<role>"
// one mesh about its own middle, given its colour by shared/Animals.
export function addAnimals(data) {
  const file = join(HERE, 'props/animals.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('animals:'))) return
  for (const a of JSON.parse(readFileSync(file, 'utf8'))) for (const m of a.meshes) addSculpt(data, `animals:${a.name}:${m.part}:${m.role}`, { m }, () => [1, 1, 1])
}

// The countryside's rocks, drifts, shrubs, grass and flowers (tools/models/props/nature.mjs, Roblox
// only): each "nature:<name>:<role>" one mesh, placed and coloured by shared/Nature. A bare winter
// tree is one model, "nature:<name>", its bark and the snow on it in their own colours. All in one
// pack, not a late one: server/Landscape plants the trees as soon as it builds the land.
const TREE_ROLES = { bark: [0x6b / 255, 0x4a / 255, 0x38 / 255], snow: [0xf4 / 255, 0xf8 / 255, 0xfb / 255] }
export function addNature(data) {
  const file = join(HERE, 'props/nature.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('nature:'))) return
  for (const a of JSON.parse(readFileSync(file, 'utf8'))) {
    if (a.meshes[0].role === 'bark') addSculpt(data, `nature:${a.name}`, Object.fromEntries(a.meshes.map((m) => [m.role, m])), (key) => TREE_ROLES[key])
    else for (const m of a.meshes) addSculpt(data, `nature:${a.name}:${m.role}`, { m }, () => [1, 1, 1])
  }
}

// The Velora Motor Museum's cars and things (tools/models/props/motor, Roblox only): each
// "motor:<name>:<group>:<n>" one mesh about its own middle, given its colour by shared/MotorShapes.
export function addMotor(data) {
  const file = join(HERE, 'props/motor.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('motor:'))) return
  for (const a of JSON.parse(readFileSync(file, 'utf8'))) for (const m of a.meshes) addSculpt(data, `motor:${a.name}:${m.group}:${m.n}`, { m }, () => [1, 1, 1])
}

// The desert's gold nuggets (tools/models/props/nuggets.mjs, Roblox only): each
// "nuggets:<name>" a lump of gold or the quartz round one, a mesh per tone in the tone's own colour.
export function addNuggets(data) {
  const file = join(HERE, 'props/nuggets.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('nuggets:'))) return
  for (const n of JSON.parse(readFileSync(file, 'utf8'))) addSculpt(data, `nuggets:${n.name}`, n.subs, (key) => [1, 3, 5].map((i) => parseInt(key.slice(i, i + 2), 16) / 255))
}

// The gold star over a player's cars on show (tools/models/props/markers.mjs, Roblox only): each
// "markers:<name>" a mesh per tone in the tone's own colour.
export function addMarkers(data) {
  const file = join(HERE, 'props/markers.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('markers:'))) return
  for (const n of JSON.parse(readFileSync(file, 'utf8'))) addSculpt(data, `markers:${n.name}`, n.subs, (key) => [1, 3, 5].map((i) => parseInt(key.slice(i, i + 2), 16) / 255))
}

// The townspeople's bodies, hair and clothes (tools/models/props/avatar.mjs, Roblox only): each
// "avatar:<name>" one white mesh, which client/TownLife colours.
export function addAvatars(data) {
  const file = join(HERE, 'props/avatar.json')
  if (!existsSync(file) || data.models.some((m) => m.id.startsWith('avatar:'))) return
  for (const p of JSON.parse(readFileSync(file, 'utf8'))) addSculpt(data, `avatar:${p.name}`, p.subs, () => [1, 1, 1])
}

// A model made of sculpted meshes in studs, each in its own colour.
// The kart circuits' ground and scenery (tools/models/props/kartart.mjs, Roblox only): each
// "race:kart-<circuit>" one model, merged and loaded with the race venues'.
export function addKartCircuits(data) {
  const file = join(HERE, 'props/karttracks.json')
  if (!existsSync(file)) return
  for (const tr of JSON.parse(readFileSync(file, 'utf8'))) {
    addScene(data, `race:kart-${tr.id}`, kartScene(tr, data.season ?? lawn.season))
    addScene(data, `race:kart-gantry-${tr.id}`, gantry(tr.wall * SCALE))
  }
  for (const [name, scene] of Object.entries({ 'stand-1': grandstand('#c9322c', 42), 'stand-2': grandstand('#2360ad', 43), prize: prizebox(), cone: cone(), carton: carton(), worker: worker(), 'palm-1': palmtree(1), 'palm-2': palmtree(2), marram: marram() })) addScene(data, `race:kart-${name}`, scene)
}

// The drag strips' street and scenery (tools/models/props/venueart.mjs) on every venue's strips and
// their horizons: "race:scene-<venue>[:<dist>|:far]", the web's model with its plain shapes swapped
// for sculpted ones. (After the web's own, so those keep their packs.)
export function addStrips(data) {
  const season = data.season ?? lawn.season
  for (const web of data.models.filter((x) => x.kind === 'race' && VENUE.test(x.id))) {
    const m = { ...web, pieces: [...web.pieces] }
    const scene = m.id.endsWith(':far') ? dressFar(data, m, season) : dressStrip(data, m, season)
    m.id = m.id.replace('race:', 'race:scene-')
    data.models.push(m)
    if (scene) addScene(data, m.id, scene)
  }
}

// Sculpted race scenery (props/sculpt.mjs Scene, in studs) as a race model, exactly as modelled.
export function addScene(data, id, scene) {
  const m = [1 / SCALE, 0, 0, 0, 0, 1 / SCALE, 0, 0, 0, 0, 1 / SCALE, 0, 0, 0, 0, 1]
  const pieces = scene.pieces().map((p) => {
    data.geos.push({ type: 'BufferGeometry', params: {}, pos: p.pos, nrm: p.nrm, idx: p.idx, simple: true })
    return { g: data.geos.length - 1, m, look: { c: p.c, o: p.o, mat: p.mat } }
  })
  const have = data.models.find((x) => x.id === id && x.kind === 'race')
  if (have) have.pieces.push(...pieces)
  else data.models.push({ id, kind: 'race', pieces })
}

function addSculpt(data, id, subs, colorOf) {
  const pos = [], nrm = [], col = [], idx = []
  for (const [key, sub] of Object.entries(subs)) {
    const base = pos.length / 3
    const c = colorOf(key)
    for (const x of sub.pos) pos.push(x)
    for (const x of sub.nrm) nrm.push(x)
    for (let v = 0; v < sub.pos.length / 3; v++) col.push(...c)
    for (const v of sub.idx) idx.push(v + base)
  }
  data.geos.push({ type: 'BufferGeometry', params: {}, pos, idx, nrm, col })
  // (Studs, so a tenth of a web unit.)
  const m = [1 / SCALE, 0, 0, 0, 0, 1 / SCALE, 0, 0, 0, 0, 1 / SCALE, 0, 0, 0, 0, 1]
  data.models.push({ id, kind: 'piece', pieces: [{ g: data.geos.length - 1, m, look: { c: '#ffffff', o: 1 } }] })
}

if (process.argv[1] !== fileURLToPath(import.meta.url)) {
  // (Imported.)
} else if (process.argv[2] === '--key') console.log(setKey(resolve(process.argv[3] ?? 'web'), exportEnv()))
else if (process.argv[2] === '--made-key') console.log(madeKey(resolve(process.argv[3] ?? 'web')))
else if (process.argv[2] === '--draw') await draw(resolve(process.argv[3] ?? 'web'), exportEnv())
else if (process.argv[2] === '--ids') putIds()
else {
  const args = process.argv.slice(2)
  const web = resolve(args[0] ?? 'web')
  const quick = args[0] === '--json' || QUICK.some((k) => process.env[k] !== undefined)
  const made = process.env.CI && !quick ? join(MADE, madeKey(web)) : null
  if (made && existsSync(made)) {
    useMade(made)
    console.log('::notice title=3D models::none changed, so the converted ones were used again')
  } else {
    await MeshoptSimplifier.ready
    const data = loadModels(args[0] === '--json' ? args[1] : quick ? render(web) : await drawParts(web, exportEnv()))
    // (tools/emulate/driver.luau reads the cabins.)
    if (!quick) writeFileSync(join(ROOT, 'build/models.json'), JSON.stringify({ cabins: data.cabins }))
    const result = convert(data)
    const list = write(result)
    writeCarShapes(result, pictured(data))
    if (made && !data.incomplete) keepMade(made)
    const s = result.stats
    console.log(`${Object.keys(result.models).length} models, ${s.parts} parts, ${s.meshes} meshes (${s.tris} triangles) in ${list.length} packs; ${s.moved} props moved out of walls, ${s.windows} windows added`)
  }
}
