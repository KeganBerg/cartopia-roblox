// Landmarks drawn from a finished 3D file instead of the converted parts (Kegan, 2026-12-11: the
// Vanguard Tower "needs to be exact"). The web game's own export of the model (web PR 748,
// tools/landmarks/<file>.glb) keeps its window textures, which the part converter
// (tools/models/build.mjs) can't: it draws each mesh in one flat colour.
//
// For each landmark this writes
//   build/landmarks/<pack>.glb   its meshes (with their texture coordinates), one node per mesh,
//                                each centred on the origin, for upload.mjs to upload as a Model
//   build/landmarks/<tex>.png    each texture with its material's colour multiplied in (a
//                                MeshPart's TextureID isn't tinted by its Color), uploaded as images
//   build/landmarks/list.json    what to upload
//   build/landmarks/meshes.json  the geometry, and parts.json the parts, for the preview tools
//   src/shared/Models/Landmarks.luau  the parts (Catalog's format, with their looks) and mesh ids;
//                                Builder draws the landmark from it once everything is uploaded.
//
// Sized to the converted model of the same name (its height in Catalog.luau), so it stands where
// and as big as the old one did.
//
//   node tools/landmarks/build.mjs

import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT = join(ROOT, 'build/landmarks')
const require = createRequire(join(ROOT, 'tools/models/package.json'))
const sharp = require('sharp')

// Which file draws which Catalog model.
const LANDMARKS = [{ model: 'landmark:vanguard', file: 'vanguard-tower.glb', short: 'vanguard' }]

const assetsFile = join(ROOT, 'tools/models/assets.json')
const assets = existsSync(assetsFile) ? JSON.parse(readFileSync(assetsFile, 'utf8')) : {}

function parseGlb(buf) {
  const jsonLen = buf.readUInt32LE(12)
  const json = JSON.parse(buf.subarray(20, 20 + jsonLen).toString('utf8'))
  const binStart = 20 + jsonLen + 8
  const bin = buf.subarray(binStart, binStart + buf.readUInt32LE(20 + jsonLen))
  return { json, bin }
}

const COMPONENTS = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }
function read(g, index) {
  const a = g.json.accessors[index]
  const view = g.json.bufferViews[a.bufferView]
  const n = COMPONENTS[a.type]
  const size = { 5126: 4, 5125: 4, 5123: 2, 5121: 1 }[a.componentType]
  const stride = view.byteStride || n * size
  const base = (view.byteOffset || 0) + (a.byteOffset || 0)
  const out = new Array(a.count * n)
  for (let i = 0; i < a.count; i++) {
    for (let k = 0; k < n; k++) {
      const o = base + i * stride + k * size
      out[i * n + k] = a.componentType === 5126 ? g.bin.readFloatLE(o) : a.componentType === 5125 ? g.bin.readUInt32LE(o) : a.componentType === 5123 ? g.bin.readUInt16LE(o) : g.bin.readUInt8(o)
    }
  }
  return out
}

const toSrgb = (c) => (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055)
const hex = (rgb) => rgb.map((c) => Math.round(Math.min(1, Math.max(0, toSrgb(c))) * 255).toString(16).padStart(2, '0')).join('')

// The top of a Catalog model (studs), from its parts' middles and sizes.
function catalogTop(name) {
  const cat = readFileSync(join(ROOT, 'src/shared/Models/Catalog.luau'), 'utf8')
  const at = cat.indexOf(`[${JSON.stringify(name)}] = {`)
  if (at < 0) return null
  const body = cat.slice(at, cat.indexOf('\n\t},', at))
  let top = -Infinity
  for (const m of body.matchAll(/\{ "\w", ([^}]*)\}/g)) {
    const v = m[1].split(', ').map(Number)
    top = Math.max(top, v[1] + v[8] / 2)
  }
  return Number.isFinite(top) ? top : null
}

// A binary glTF of meshes (positions, normals, texture coordinates), one node each named by key.
function writeGlb(meshes) {
  const chunks = []
  let offset = 0
  const views = [], accessors = [], gmeshes = [], nodes = []
  const push = (buf, target) => {
    const pad = (4 - (buf.byteLength % 4)) % 4
    views.push({ buffer: 0, byteOffset: offset, byteLength: buf.byteLength, target })
    chunks.push(Buffer.from(buf.buffer, buf.byteOffset, buf.byteLength), Buffer.alloc(pad))
    offset += buf.byteLength + pad
    return views.length - 1
  }
  for (const m of meshes) {
    const P = new Float32Array(m.pos), N = new Float32Array(m.nrm), U = new Float32Array(m.uv), I = new Uint32Array(m.idx)
    const lo = [0, 1, 2].map((k) => Math.min(...m.pos.filter((_, i) => i % 3 === k)))
    const hi = [0, 1, 2].map((k) => Math.max(...m.pos.filter((_, i) => i % 3 === k)))
    accessors.push({ bufferView: push(P, 34962), componentType: 5126, count: P.length / 3, type: 'VEC3', min: lo, max: hi })
    accessors.push({ bufferView: push(N, 34962), componentType: 5126, count: N.length / 3, type: 'VEC3' })
    accessors.push({ bufferView: push(U, 34962), componentType: 5126, count: U.length / 2, type: 'VEC2' })
    accessors.push({ bufferView: push(I, 34963), componentType: 5125, count: I.length, type: 'SCALAR' })
    const a = accessors.length - 4
    gmeshes.push({ name: m.key, primitives: [{ attributes: { POSITION: a, NORMAL: a + 1, TEXCOORD_0: a + 2 }, indices: a + 3, material: 0 }] })
    nodes.push({ name: m.key, mesh: gmeshes.length - 1 })
  }
  const bin = Buffer.concat(chunks)
  const json = {
    asset: { version: '2.0', generator: 'cartopia-roblox tools/landmarks' },
    scene: 0,
    scenes: [{ nodes: nodes.map((_, i) => i) }],
    nodes,
    meshes: gmeshes,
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

const num = (x) => String(Math.round(x * 1e4) / 1e4)

mkdirSync(OUT, { recursive: true })
const list = []
const preview = {}
const previewParts = {}
let lua = `-- GENERATED by tools/landmarks/build.mjs from the finished 3D files in tools/landmarks. Don't edit.
-- Landmarks drawn from those files (with their textures) instead of Catalog's converted parts, once
-- every mesh and picture is uploaded (Builder). Parts are in Catalog's format, with the look in
-- place of its index: { color, transparency, material, texture = <uploaded picture id> }.
local Landmarks = {}

Landmarks.MODELS = {
`
let meshLua = ''
for (const lm of LANDMARKS) {
  const file = readFileSync(join(HERE, lm.file))
  const hash = createHash('sha1').update(file).update(readFileSync(fileURLToPath(import.meta.url))).digest('hex').slice(0, 8)
  const g = parseGlb(file)
  // Every mesh node (the files have no node transforms: positions are in the model's own frame).
  const nodes = g.json.nodes.filter((n) => n.mesh !== undefined)
  if (g.json.nodes.some((n) => n.matrix || n.translation || n.rotation || n.scale)) throw new Error(`${lm.file}: node transforms aren't supported`)
  let glbTop = 0
  for (const n of nodes) for (const p of g.json.meshes[n.mesh].primitives) glbTop = Math.max(glbTop, g.json.accessors[p.attributes.POSITION].max[1])
  const top = catalogTop(lm.model)
  const S = top ? top / glbTop : 10 / 5.5
  const meshes = []
  const parts = []
  const textures = new Map()
  let i = 0
  for (const n of nodes) {
    for (const prim of g.json.meshes[n.mesh].primitives) {
      i++
      const key = `lm${lm.short}${String(i).padStart(2, "0")}${hash}`
      const pos = read(g, prim.attributes.POSITION).map((v) => v * S)
      const nrm = prim.attributes.NORMAL !== undefined ? read(g, prim.attributes.NORMAL) : new Array(pos.length).fill(0)
      let uv = prim.attributes.TEXCOORD_0 !== undefined ? read(g, prim.attributes.TEXCOORD_0) : new Array((pos.length / 3) * 2).fill(0)
      const idx = prim.indices !== undefined ? read(g, prim.indices) : [...Array(pos.length / 3).keys()]
      const mat = g.json.materials[prim.material ?? 0] ?? {}
      const pbr = mat.pbrMetallicRoughness ?? {}
      const f = pbr.baseColorFactor ?? [1, 1, 1, 1]
      const texInfo = pbr.baseColorTexture
      // A repeating texture (the plaza's paving): its repeat baked into the coordinates.
      const tr = texInfo?.extensions?.KHR_texture_transform
      if (tr?.scale) uv = uv.map((v, k) => v * tr.scale[k % 2])
      // Centred on the origin, as Builder places a mesh by its middle.
      const lo = [0, 1, 2].map((k) => Math.min(...pos.filter((_, j) => j % 3 === k)))
      const hi = [0, 1, 2].map((k) => Math.max(...pos.filter((_, j) => j % 3 === k)))
      const mid = lo.map((l, k) => (l + hi[k]) / 2)
      const size = lo.map((l, k) => Math.max(hi[k] - l, 0.05))
      const centred = pos.map((v, j) => v - mid[j % 3])
      meshes.push({ key, pos: centred, nrm, uv, idx })
      preview[key] = { pos: centred.map((x) => Math.round(x * 1e4) / 1e4), idx, uv: uv.map((x) => Math.round(x * 1e4) / 1e4), size }
      // Its look: see-through glass, polished metal, or plain; textured ones carry their picture.
      const transparency = Math.round((1 - f[3]) * 100) / 100
      const material = texInfo ? 'SmoothPlastic' : transparency > 0.05 ? 'Glass' : (pbr.metallicFactor ?? 0) >= 0.5 && (pbr.roughnessFactor ?? 1) <= 0.4 ? 'Metal' : 'SmoothPlastic'
      let texture = null
      if (texInfo) {
        const t = `${texInfo.index}:${f.slice(0, 3).map((x) => x.toFixed(4)).join(',')}`
        if (!textures.has(t)) textures.set(t, { name: `landmarktex:${lm.short}:${textures.size + 1}:${hash}`, index: texInfo.index, factor: f })
        texture = textures.get(t).name
      }
      parts.push({ key, mid, size, color: hex(f.slice(0, 3)), transparency, material, texture })
    }
  }
  // The pictures, each multiplied by its material's colour (in linear light, as three.js does).
  for (const t of textures.values()) {
    const img = g.json.images[g.json.textures[t.index].source]
    const view = g.json.bufferViews[img.bufferView]
    const png = g.bin.subarray(view.byteOffset || 0, (view.byteOffset || 0) + view.byteLength)
    const { data, info } = await sharp(png).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
    const lin = (c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4)
    for (let p = 0; p < data.length; p += 4) for (let k = 0; k < 3; k++) data[p + k] = Math.round(toSrgb(lin(data[p + k] / 255) * t.factor[k]) * 255)
    const fileName = `${t.name.replaceAll(':', '-')}.png`
    await sharp(data, { raw: info }).png().toFile(join(OUT, fileName))
    list.push({ name: t.name, file: fileName, image: true })
  }
  const pack = `landmark:${lm.short}:${hash}`
  const packFile = `${pack.replaceAll(':', '-')}.glb`
  writeFileSync(join(OUT, packFile), writeGlb(meshes))
  list.push({ name: pack, file: packFile })
  const packId = assets[pack] ?? 0
  previewParts[lm.model] = parts
  lua += `\t[${JSON.stringify(lm.model)}] = {\n`
  for (const p of parts) {
    const tex = p.texture ? `, texture = ${assets[p.texture] ?? 0}` : ''
    lua += `\t\t{ "m", ${p.mid.map(num).join(', ')}, 0, 0, 0, 1, ${p.size.map(num).join(', ')}, { color = "#${p.color}", transparency = ${p.transparency}, material = "${p.material}"${tex} }, ${JSON.stringify(p.key)} },\n`
    meshLua += `\t[${JSON.stringify(p.key)}] = { asset = ${packId}, size = Vector3.new(${p.size.map(num).join(', ')}) },\n`
  }
  lua += '\t},\n'
  console.log(`${lm.model}: ${parts.length} meshes, ${textures.size} pictures, x${S.toFixed(3)} (${pack} ${packId ? 'uploaded' : 'not uploaded yet'})`)
}
lua += `}\n\n-- Each mesh's pack (0 until uploaded) and size, as Meshes.MESHES.\nLandmarks.MESHES = {\n${meshLua}}\n\nreturn Landmarks\n`
writeFileSync(join(ROOT, 'src/shared/Models/Landmarks.luau'), lua)
writeFileSync(join(OUT, 'list.json'), JSON.stringify(list, null, 1))
writeFileSync(join(OUT, 'meshes.json'), JSON.stringify(preview))
writeFileSync(join(OUT, 'parts.json'), JSON.stringify(previewParts))
