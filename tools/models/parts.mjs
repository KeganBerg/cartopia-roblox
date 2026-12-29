// Draws the web game's models (export.test.tsx) in parts, side by side, and keeps each part until
// something it's made from changes: redrawing every car with every mod one after another took a
// publish 40 minutes, and most merges change no model at all.
//
//   node tools/models/build.mjs --key <web repo>   the name of everything drawn now (publish.yml's cache)
//   node tools/models/build.mjs --draw <web repo>  draws what's missing, without converting it
//
// A part lives in build/parts/<name>-<key>/. Its key is a hash of all it's drawn from: the web game's
// source with the Roblox-only additions put in (tools/*/apply.mjs), its packages, export.test.tsx, the
// season, and for the land the world's own measures and countryside (tools/landfar). A part is only
// ever used again when every one of those is the same to the byte, so the result is the same as drawing
// it all afresh. (Anything new the export reads has to go in partKey too.)
import { execFileSync, spawn } from 'node:child_process'
import { createHash } from 'node:crypto'
import { copyFileSync, createReadStream, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { availableParallelism, totalmem } from 'node:os'
import { basename, dirname, join, relative, resolve } from 'node:path'
import { createInterface } from 'node:readline'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const DIR = join(ROOT, 'build/parts')
const TEST = '__rbx_export__.test.tsx'
// The cars take by far the longest, so they're dealt out into this many parts.
const CAR_PARTS = 8
const PARTS = [
  ...Array.from({ length: CAR_PARTS }, (_, i) => ({ name: `cars-${i + 1}`, part: 'cars', shard: `${i}/${CAR_PARTS}` })),
  { name: 'buildings', part: 'buildings' },
  { name: 'scenes', part: 'scenes' },
  { name: 'land', part: 'land' },
]
// What each part may use of the computer's memory, in GB.
const PART_GB = 3.5

const sha = (...bits) => {
  const h = createHash('sha256')
  for (const b of bits) h.update(b).update('\0')
  return h.digest('hex')
}
function files(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? files(join(dir, e.name)) : [join(dir, e.name)])).sort()
}
// A Luau script and every one it requires.
function luauFiles(file, seen = new Set()) {
  if (seen.has(file)) return seen
  seen.add(file)
  const src = readFileSync(file, 'utf8')
  for (const [, path] of src.matchAll(/require\(\s*"([^"]+)"\s*\)/g)) {
    const at = resolve(dirname(file), path)
    const hit = [`${at}.luau`, join(at, 'init.luau'), `${at}.lua`].find(existsSync)
    if (!hit) throw new Error(`${relative(ROOT, file)} requires ${path}, which isn't there`)
    luauFiles(hit, seen)
  }
  return seen
}

export function partKeys(web, env) {
  const drawn = [...files(join(web, 'src')).filter((f) => basename(f) !== TEST), ...['package-lock.json', 'vite.config.ts', 'tsconfig.json', 'tsconfig.app.json'].map((f) => join(web, f)).filter(existsSync)]
  const common = sha(
    process.versions.v8,
    readFileSync(join(HERE, 'export.test.tsx')),
    process.env.RBX_SEASON ?? `month ${new Date().getUTCMonth() + 1}`,
    ...drawn.flatMap((f) => [relative(web, f), readFileSync(f)]),
  )
  const hasLuau = (process.env.PATH ?? '').split(':').some((d) => existsSync(join(d, 'luau')))
  const land = sha(common, String(hasLuau), JSON.stringify(Object.entries(env).filter(([k]) => k.startsWith('RBX_') && k !== 'RBX_ROOT')), ...[...luauFiles(join(ROOT, 'tools/landfar/dump.luau'))].sort().flatMap((f) => [relative(ROOT, f), readFileSync(f)]))
  return PARTS.map((p) => ({ ...p, dir: join(DIR, `${p.name}-${(p.part === 'land' ? land : common).slice(0, 20)}`) }))
}
// All of them together, as one name.
export const setKey = (web, env) => sha(...partKeys(web, env).map((p) => basename(p.dir))).slice(0, 20)

// Draws the parts that aren't there, a few at a time, and clears out old ones.
export async function draw(web, env) {
  const parts = partKeys(web, env)
  const want = new Set(parts.map((p) => basename(p.dir)))
  mkdirSync(DIR, { recursive: true })
  for (const d of readdirSync(DIR)) if (!want.has(d)) rmSync(join(DIR, d), { recursive: true, force: true })
  const todo = parts.filter((p) => !existsSync(p.dir))
  console.log(`${process.env.CI ? '::notice title=3D models::' : '3D models: '}${parts.length - todo.length} of ${parts.length} parts unchanged, ${todo.length ? `drawing ${todo.map((p) => p.name).join(', ')}` : 'nothing to draw'}`)
  if (!todo.length) return parts
  const test = join(web, 'src', TEST)
  copyFileSync(join(HERE, 'export.test.tsx'), test)
  const running = new Set()
  const one = (p) => new Promise((done, fail) => {
    const tmp = `${p.dir}.tmp`
    rmSync(tmp, { recursive: true, force: true })
    mkdirSync(tmp, { recursive: true })
    const began = Date.now()
    const child = spawn(process.execPath, [join(web, 'node_modules/vitest/vitest.mjs'), 'run', `src/${TEST}`], {
      cwd: web,
      stdio: ['ignore', 'pipe', 'pipe'],
      env: { ...process.env, ...env, NODE_OPTIONS: `${process.env.NODE_OPTIONS ?? ''} --max-old-space-size=11000`.trim(), RBX_PART: p.part, RBX_SHARD: p.shard ?? '0/1', RBX_MODELS_OUT: join(tmp, 'models.json') },
    })
    running.add(child)
    let log = ''
    for (const s of [child.stdout, child.stderr]) s.on('data', (d) => (log = (log + d).slice(-20000)))
    child.on('error', fail)
    child.on('close', (code) => {
      running.delete(child)
      if (code !== 0) return fail(new Error(`drawing ${p.name} failed (${code}):\n${log}`))
      renameSync(tmp, p.dir)
      console.log(`  ${p.name}: drawn in ${Math.round((Date.now() - began) / 1000)} s`)
      done()
    })
  })
  const queue = [...todo]
  const workers = Math.max(1, Math.min(availableParallelism(), Math.floor(totalmem() / 2 ** 30 / PART_GB)))
  try {
    await Promise.all(Array.from({ length: workers }, async () => {
      for (let p = queue.shift(); p; p = queue.shift()) await one(p)
    }))
  } finally {
    queue.length = 0
    for (const child of running) child.kill()
    rmSync(test, { force: true })
  }
  return parts
}

// Puts the parts together in the order one whole export lists them, and shapes drawn in several
// parts once.
async function join_(parts) {
  const geos = [], seen = new Map(), stretches = [], drawn = {}
  for (const p of parts) {
    const data = JSON.parse(readFileSync(join(p.dir, 'models.json'), 'utf8'))
    drawn[p.part] ??= data
    const ids = []
    for await (const line of createInterface({ input: createReadStream(join(p.dir, data.geosFile)), crlfDelay: Infinity })) {
      if (!line) continue
      const sum = createHash('sha1').update(line).digest('base64')
      let id = seen.get(sum)
      if (id === undefined) seen.set(sum, (id = geos.push(JSON.parse(line)) - 1))
      ids.push(id)
    }
    for (const m of data.models) for (const piece of m.pieces) piece.g = ids[piece.g]
    data.marks.forEach((mark, i) => {
      const next = data.marks[i + 1]
      const tables = {}
      for (const name of TABLES) tables[name] = Object.entries(data[name] ?? {}).slice(mark.had[name] ?? 0, next ? next.had[name] ?? 0 : undefined)
      stretches.push({ order: mark.order, models: data.models.slice(mark.at, next?.at), tables })
    })
  }
  stretches.sort((a, b) => a.order[0] - b.order[0] || (a.order[1] ?? 0) - (b.order[1] ?? 0))
  const { marks, ...rest } = drawn.scenes
  const out = { ...rest, incomplete: Object.values(drawn).some((d) => d.incomplete), geosFile: undefined, geos, models: stretches.flatMap((s) => s.models), textures: drawn.buildings.textures, turbines: drawn.land.turbines, city: drawn.land.city }
  for (const name of TABLES) {
    out[name] = {}
    for (const s of stretches) for (const [k, v] of s.tables[name]) out[name][k] ??= v
  }
  // (The riderless bikes' wheels are their own bike's: export.test.tsx.)
  for (const m of out.models) if (m.id.startsWith('bike:')) delete out.wheelsOf[m.id]
  for (const m of out.models) {
    const base = m.id.startsWith('bike:') ? out.wheelsOf[m.id.slice(5)] : undefined
    if (base) out.wheelsOf[m.id] = base
  }
  // The pictures the export painted, where build.mjs and upload.mjs look for them.
  const tex = join(ROOT, 'build/textures')
  mkdirSync(tex, { recursive: true })
  for (const f of files(join(parts.find((p) => p.part === 'buildings').dir, 'textures'))) copyFileSync(f, join(tex, basename(f)))
  // One that left something out isn't used again.
  for (const p of parts) if (drawn[p.part].incomplete) rmSync(p.dir, { recursive: true, force: true })
  return out
}
const TABLES = ['cabins', 'hatSpots', 'modDrops', 'modRedraws', 'wheelsOf', 'rimsOf', 'spinsOf', 'stanceOf', 'panelDrops', 'trimOf']

// Every model, drawn or kept: what export.test.tsx's own models.json holds, with its shapes.
export async function drawParts(web, env) {
  return join_(await draw(web, env))
}
