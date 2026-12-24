// Bakes the event trophies (trophy.js) into the animated pictures the game shows: one picture per
// trophy and grade, a 5 x 5 grid of 204-pixel frames (25 frames, 12.5 a second, a 2-second loop),
// with see-through background and the glow kept as soft alpha. client/TrophyPic plays them.
//
//   node tools/trophies/bake.mjs            writes tools/trophies/art/<kind>-<grade>.png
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
export const GRID = 5, CELL = 204, FRAMES = 25, LOOP = 2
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
const S = ${CELL * 2}
const color = document.createElement('canvas'), mask = document.createElement('canvas')
const out = document.createElement('canvas'); out.width = out.height = ${CELL}
let cur = null
window.setup = (kind, grade) => {
  if (cur) { cur.s.renderer.dispose(); cur.m.renderer.dispose() }
  const s = stage(color, S, S, { bg: 0x000000, bloom: 0.6 })
  const t = makeTrophy(lookFor(kind, grade)); s.scene.add(t)
  const tick = addEffects(t, kind, grade)
  // The mask: the same trophy, plain white, no effects or bloom.
  const m = { renderer: new THREE.WebGLRenderer({ canvas: mask, antialias: true, preserveDrawingBuffer: true }), scene: new THREE.Scene() }
  m.renderer.setSize(S, S, false); m.scene.background = new THREE.Color(0)
  const tm = makeTrophy(lookFor(kind, grade)); tm.traverse((o) => { if (o.isMesh) o.material = new THREE.MeshBasicMaterial({ color: 0xffffff, side: THREE.DoubleSide }) }); m.scene.add(tm)
  for (const cam of [s.camera]) { cam.position.set(0, 2.1, 9.4); cam.lookAt(0, 1.95, 0) }
  cur = { s, t, tick, m, tm }
  return true
}
window.frame = (i) => {
  const time = i / ${FRAMES} * ${LOOP}
  const sway = Math.sin(time / ${LOOP} * Math.PI * 2) * 0.35
  cur.t.rotation.y = sway; cur.tm.rotation.y = sway
  cur.tick(time, Math.round(time * 30))
  cur.tm.userData.top.rotation.copy(cur.t.userData.top.rotation); cur.tm.userData.top.position.copy(cur.t.userData.top.position)
  if (cur.tm.userData.top.userData.cloth) wave(cur.tm.userData.top.userData.cloth, time)
  cur.s.comp.render(); cur.m.renderer.render(cur.m.scene, cur.s.camera)
  const g = out.getContext('2d', { willReadFrequently: true })
  g.clearRect(0, 0, ${CELL}, ${CELL}); g.drawImage(mask, 0, 0, ${CELL}, ${CELL}); const mk = g.getImageData(0, 0, ${CELL}, ${CELL}).data
  g.clearRect(0, 0, ${CELL}, ${CELL}); g.drawImage(color, 0, 0, ${CELL}, ${CELL}); const im = g.getImageData(0, 0, ${CELL}, ${CELL})
  const d = im.data
  for (let k = 0; k < d.length; k += 4) {
    // Glow fades out well inside the frame's edge (no hard edge where a frame is cut off).
    const px = (k / 4) % ${CELL}, py = Math.floor(k / 4 / ${CELL})
    const r = Math.hypot(px - ${CELL / 2}, py - ${CELL / 2}) / ${CELL / 2}
    const edge = Math.min(1, Math.max(0, (0.98 - r) / 0.3))
    const fall = edge * edge * (3 - 2 * edge)
    const mx = Math.max(d[k], d[k + 1], d[k + 2]) / 255
    const a = Math.max(mk[k] / 255, Math.min(1, mx * 1.1) * fall)
    if (a < 0.004) { d[k] = d[k + 1] = d[k + 2] = d[k + 3] = 0; continue }
    d[k] = Math.min(255, d[k] / a); d[k + 1] = Math.min(255, d[k + 1] / a); d[k + 2] = Math.min(255, d[k + 2] / a); d[k + 3] = Math.round(a * 255)
  }
  g.putImageData(im, 0, 0)
  return out.toDataURL('image/png')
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
const only = process.argv[2]
const ONE_GRADE = new Set(['ironskull', 'hellfire', 'toptown', 'abyss', 'endless'])
for (const kind of KINDS) {
  for (let grade = 1; grade <= 4; grade++) {
    if (only && `${kind}-${grade}` !== only) continue
    // The secrets' and the Endless Depths' trophies come in one grade (Events.award gives grade 4).
    if (ONE_GRADE.has(kind) && grade !== 4) continue
    // The chapter trophies come in bronze, silver and gold.
    if (CHAPTERS.includes(kind) && grade === 4) continue
    await p.evaluate(([k, g]) => window.setup(k, g), [LOOK[kind], grade])
    const tiles = []
    for (let i = 0; i < FRAMES; i++) {
      const url = await p.evaluate((n) => window.frame(n), i)
      tiles.push({ input: Buffer.from(url.split(',')[1], 'base64'), left: (i % GRID) * CELL, top: Math.floor(i / GRID) * CELL })
    }
    const png = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(tiles).png({ compressionLevel: 9, adaptiveFiltering: true }).toBuffer()
    writeFileSync(join(OUT, `${kind}-${grade}.png`), png)
    console.log(`${kind}-${grade}: ${(png.length / 1024).toFixed(0)} KB`)
  }
}
await browser.close()
server.close()
