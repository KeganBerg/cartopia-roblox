// Bakes the event trophies (trophy.js) into the animated pictures the game shows, with a see-through
// background and the glow kept as soft alpha. client/TrophyPic plays them. Two sizes of each:
//   art/<kind>-<grade>.webp        one 1024 sheet, 5 x 5 frames of 204 pixels, 12.5 a second (lists)
//   art/<kind>-<grade>-big<n>.webp three 1024 sheets, 3 x 3 frames of 341 pixels each, 27 frames,
//                                  13.5 a second (the reveal and anywhere it's shown large)
// both a 2-second loop.
//
//   node tools/trophies/bake.mjs [kind or kind-grade ...]    (default: every one)
//
// Needs three (THREE_DIR, default: a node_modules with three in it next to tools/models or the web
// checkout) and playwright with a Chromium. The pictures are kept in the repo, so publishing only
// uploads them (build.mjs); bake again after changing trophy.js. Full colour, not a 256-colour palette:
// the palette's dithering speckled the soft glows (Kegan 2026-12-21: "I can still see the dots").

import { createServer } from 'node:http'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, extname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const OUT = join(HERE, 'art')
mkdirSync(OUT, { recursive: true })
// chapter1..chapter7: the campaign's chapter trophies (bronze, silver, gold only; shared/RaceUnlocks).
export const CHAPTERS = ['chapter1', 'chapter2', 'chapter3', 'chapter4', 'chapter5', 'chapter6', 'chapter7']
export const KINDS = ['inferno', 'storm', 'frost', 'starfall', 'void', 'ironskull', 'hellfire', 'toptown', 'abyss', 'endless', ...CHAPTERS]
export const LOOP = 2
export const SMALL = { grid: 5, cell: 204, frames: 25 }, BIG = { grid: 3, cell: 341, frames: 27 }
const THREE_DIR = process.env.THREE_DIR ?? [join(ROOT, 'web/node_modules/three'), join(ROOT, 'tools/models/node_modules/three'), '/tmp/web/node_modules/three'].find((d) => existsSync(d))
if (!THREE_DIR) throw new Error('bake: no three found (set THREE_DIR)')
const req = createRequire(process.env.PLAYWRIGHT_FROM ?? join(ROOT, 'web/package.json'))
let chromium
try { ({ chromium } = req('playwright')) } catch { ({ chromium } = createRequire('/opt/node-tools/')('playwright')) }

// trophy.js names its kinds after the previews; the game's ids map onto them.
const LOOK = { inferno: 'inferno', storm: 'storm', frost: 'frost', starfall: 'cosmic', void: 'void', ironskull: 'ironskull', hellfire: 'hellfire', toptown: 'toptown', abyss: 'abyss', endless: 'endless', ...Object.fromEntries(CHAPTERS.map((c) => [c, c])) }

const page = `<!doctype html><html><head><script type="importmap">{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script></head><body>
<script type="module">
import { makeTrophy, addEffects, stage, lookFor, setLoop, wave, THREE } from '/trophy.js'
setLoop(${LOOP})
const SS = 2 // drawn at twice the size (and with 4 samples a pixel), averaged down
const color = document.createElement('canvas'), mask = document.createElement('canvas')
let cur = null
window.setup = (kind, grade, cell, frames) => {
  if (cur) { cur.s.comp.dispose(); cur.s.renderer.dispose(); cur.m.renderer.dispose() }
  const S = cell * SS
  const s = stage(color, S, S, { bg: 0x000000, bloom: 0.6 })
  s.comp.renderToScreen = false
  const look = lookFor(kind, grade)
  const t = makeTrophy(look); s.scene.add(t)
  const tick = addEffects(t, kind, grade)
  // The mask: the same trophy, plain white, no effects or bloom.
  const m = { renderer: new THREE.WebGLRenderer({ canvas: mask, antialias: true, preserveDrawingBuffer: true }), scene: new THREE.Scene() }
  m.renderer.setSize(S, S, false); m.scene.background = new THREE.Color(0)
  const tm = makeTrophy(look); tm.traverse((o) => { if (o.isMesh) o.material = new THREE.MeshBasicMaterial({ color: 0xffffff, side: THREE.DoubleSide }) }); m.scene.add(tm)
  s.camera.position.set(0, 2.1, 9.4); s.camera.lookAt(0, 1.95, 0)
  cur = { s, t, tick, m, tm, S, cell, frames }
  return true
}
window.frame = (i) => {
  const { S, cell, frames } = cur
  const time = i / frames * ${LOOP}
  const sway = Math.sin(time / ${LOOP} * Math.PI * 2) * 0.35
  cur.t.rotation.y = sway; cur.tm.rotation.y = sway
  cur.tick(time, Math.round(time * 30))
  cur.tm.userData.top.rotation.copy(cur.t.userData.top.rotation); cur.tm.userData.top.position.copy(cur.t.userData.top.position)
  if (cur.tm.userData.top.userData.cloth) wave(cur.tm.userData.top.userData.cloth, time)
  cur.s.comp.render(); cur.m.renderer.render(cur.m.scene, cur.s.camera)
  // Read before rounding to 8 bits: a faint glow divided by its own small alpha would otherwise
  // come out in muddy steps.
  const half = new Uint16Array(S * S * 4), F = THREE.DataUtils.fromHalfFloat
  cur.s.renderer.readRenderTargetPixels(cur.s.comp.readBuffer, 0, 0, S, S, half)
  const gl = cur.m.renderer.getContext(), mk = new Uint8Array(S * S * 4)
  gl.readPixels(0, 0, S, S, gl.RGBA, gl.UNSIGNED_BYTE, mk)
  const out = new Uint8Array(cell * cell * 4)
  for (let y = 0; y < cell; y++) for (let x = 0; x < cell; x++) {
    let r = 0, g = 0, b = 0, m = 0
    for (let q = 0; q < SS * SS; q++) {
      const k = ((S - 1 - y * SS - Math.floor(q / SS)) * S + x * SS + q % SS) * 4
      r += Math.min(1, F(half[k])); g += Math.min(1, F(half[k + 1])); b += Math.min(1, F(half[k + 2])); m += mk[k] / 255
    }
    const n = SS * SS; r /= n; g /= n; b /= n; m /= n
    // Glow fades out well inside the frame's edge (no hard edge where a frame is cut off).
    const d = Math.hypot(x - cell / 2, y - cell / 2) / (cell / 2), e = Math.min(1, Math.max(0, (0.98 - d) / 0.3))
    const top = Math.max(r, g, b), glow = Math.max(0, (top - 0.008) / 0.992) ** 0.82 * e * e * (3 - 2 * e)
    const a = Math.max(m, glow), k = (y * cell + x) * 4
    if (a < 0.003) continue
    const c = Math.max(m, top)
    out[k] = Math.round(255 * Math.min(1, r / c)); out[k + 1] = Math.round(255 * Math.min(1, g / c)); out[k + 2] = Math.round(255 * Math.min(1, b / c)); out[k + 3] = Math.round(a * 255)
  }
  let str = ''
  for (let k = 0; k < out.length; k += 32768) str += String.fromCharCode.apply(null, out.subarray(k, k + 32768))
  return btoa(str)
}
window.READY = true
</script></body></html>`

const types = { '.js': 'text/javascript', '.html': 'text/html' }
const server = createServer((q, r) => {
  const u = decodeURIComponent(new URL(q.url, 'http://x').pathname)
  let f = null
  if (u === '/bake.html') { r.writeHead(200, { 'content-type': 'text/html' }); return r.end(page) }
  if (u === '/trophy.js') f = join(HERE, 'trophy.js')
  else if (u.startsWith('/three/')) f = join(THREE_DIR, u.slice(7))
  if (!f || !existsSync(f)) return r.writeHead(404).end()
  r.writeHead(200, { 'content-type': types[extname(f)] ?? 'application/octet-stream' }); r.end(readFileSync(f))
})
await new Promise((res) => server.listen(0, '127.0.0.1', res))
const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const p = await browser.newPage({ viewport: { width: 600, height: 600 } })
p.on('pageerror', (e) => console.error(e))
await p.goto(`http://127.0.0.1:${server.address().port}/bake.html`)
await p.waitForFunction('window.READY === true', null, { timeout: 120000 })
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const only = process.argv.slice(2)
const ONE_GRADE = new Set(['ironskull', 'hellfire', 'toptown', 'abyss', 'endless'])
for (const kind of KINDS) {
  for (let grade = 1; grade <= 4; grade++) {
    if (only.length && !only.includes(kind) && !only.includes(`${kind}-${grade}`)) continue
    // The secrets' and the Endless Depths' trophies come in one grade (Events.award gives grade 4).
    if (ONE_GRADE.has(kind) && grade !== 4) continue
    // The chapter trophies come in bronze, silver and gold.
    if (CHAPTERS.includes(kind) && grade === 4) continue
    for (const { grid, cell, frames, big } of [SMALL, { ...BIG, big: true }]) {
      await p.evaluate((a) => window.setup(...a), [LOOK[kind], grade, cell, frames])
      const per = grid * grid
      for (let sheet = 0; sheet * per < frames; sheet++) {
        const px = Buffer.alloc(1024 * 1024 * 4)
        for (let i = 0; i < per; i++) {
          const f = Buffer.from(await p.evaluate((n) => window.frame(n), sheet * per + i), 'base64')
          const x0 = (i % grid) * cell, y0 = Math.floor(i / grid) * cell
          for (let y = 0; y < cell; y++) f.copy(px, ((y0 + y) * 1024 + x0) * 4, y * cell * 4, (y + 1) * cell * 4)
        }
        const name = `${kind}-${grade}${big ? `-big${sheet + 1}` : ''}`
        const pic = await sharp(px, { raw: { width: 1024, height: 1024, channels: 4 } }).webp({ quality: 90, alphaQuality: 100, smartSubsample: true, effort: 4 }).toBuffer()
        writeFileSync(join(OUT, `${name}.webp`), pic)
        console.log(`${name}: ${(pic.length / 1024).toFixed(0)} KB`)
      }
    }
  }
}
await browser.close()
server.close()
