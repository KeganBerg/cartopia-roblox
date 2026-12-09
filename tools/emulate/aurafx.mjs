// Plays Lucky Roll's auras over time, from the exact values the game uses (build/aura-looks.json,
// written by tools/emulate/auras.luau from client/Auras.LOOKS), on a stand-in player, and saves a
// short GIF of each. It runs each emitter the way Roblox does: its Rate, Lifetime, Speed,
// SpreadAngle, Acceleration, Drag, RotSpeed, Size and Color over life, the fade every aura uses,
// and LightEmission as additive light. Each ring is drawn as its two curved beams (core + glow).
// Textures are drawn stand-ins for Roblox's built-in sparkles/fire/smoke/glow, close but not exact.
//
//   node tools/emulate/aurafx.mjs <dir with three installed> [ids...]   (default: every aura)
//
// writes build/aura-<id>.gif (and a still, build/aura-<id>.png). Needs ffmpeg. CHROMIUM=<path>.

import { readFileSync, writeFileSync, mkdirSync, copyFileSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { execFileSync } from 'node:child_process'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')
const [web = '/tmp/rweb', ...want] = process.argv.slice(2)
const looks = JSON.parse(readFileSync(join(ROOT, 'build/aura-looks.json'), 'utf8'))
const ids = want.length ? want : Object.keys(looks)
const SIZE = 420, FPS = 15, SECONDS = 2.4

const dir = join(resolve(web), '.aura-fx')
mkdirSync(dir, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
const threeDir = dirname(req.resolve('three'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(threeDir, f), join(dir, f))

const page = `<!doctype html><html><body style="margin:0;background:#000">
<canvas id="c" width="${SIZE}" height="${SIZE}"></canvas>
<script type="module">
import * as T from './three.module.js'
const renderer = new T.WebGLRenderer({ canvas: document.getElementById('c'), antialias: true, preserveDrawingBuffer: true })
renderer.outputColorSpace = T.SRGBColorSpace
// Roblox's built-in particle textures, drawn: a four-point sparkle, a flame, a smoke puff, a glow.
function tex(kind) {
  const cv = document.createElement('canvas'); cv.width = cv.height = 128
  const g = cv.getContext('2d')
  const radial = (r0, stops) => { const gr = g.createRadialGradient(64, 64, 0, 64, 64, r0); for (const [o, c] of stops) gr.addColorStop(o, c); g.fillStyle = gr; g.fillRect(0, 0, 128, 128) }
  if (kind.includes('sparkles')) {
    radial(40, [[0, 'rgba(255,255,255,1)'], [0.25, 'rgba(255,255,255,.55)'], [1, 'rgba(255,255,255,0)']])
    g.globalCompositeOperation = 'lighter'
    for (const [w, h] of [[6, 62], [62, 6]]) { const gr = g.createRadialGradient(64, 64, 0, 64, 64, 62); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.beginPath(); g.ellipse(64, 64, w, h, 0, 0, Math.PI * 2); g.fill() }
  } else if (kind.includes('fire')) {
    g.save(); g.translate(64, 76); g.scale(0.75, 1.25)
    const gr = g.createRadialGradient(0, 0, 0, 0, 0, 50); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.45, 'rgba(255,255,255,.6)'); gr.addColorStop(1, 'rgba(255,255,255,0)')
    g.fillStyle = gr; g.beginPath(); g.arc(0, 0, 50, 0, Math.PI * 2); g.fill(); g.restore()
  } else if (kind.includes('smoke')) {
    for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2, x = 64 + Math.cos(a) * 18, y = 64 + Math.sin(a) * 18; const gr = g.createRadialGradient(x, y, 0, x, y, 34); gr.addColorStop(0, 'rgba(255,255,255,.45)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 128, 128) }
  } else {
    radial(62, [[0, 'rgba(255,255,255,.9)'], [0.5, 'rgba(255,255,255,.35)'], [1, 'rgba(255,255,255,0)']])
  }
  const t = new T.CanvasTexture(cv); t.colorSpace = T.SRGBColorSpace; return t
}
const texCache = {}
const lerp = (a, b, f) => a + (b - a) * f
const colorAt = (cols, f) => { const n = cols.length - 1; if (n === 0) return new T.Color(cols[0]); const x = Math.min(n, f * n), i = Math.min(n - 1, Math.floor(x)); return new T.Color(cols[i]).lerp(new T.Color(cols[i + 1]), x - i) }
// The fade every aura particle uses (client/Auras fade()): 1 -> .2 at 15% -> .35 at 75% -> 1.
const fade = (f) => f < 0.15 ? lerp(1, 0.2, f / 0.15) : f < 0.75 ? lerp(0.2, 0.35, (f - 0.15) / 0.6) : lerp(0.35, 1, (f - 0.75) / 0.25)
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const range = (r) => lerp(r[0], r[1], rnd())

window.play = (look, frames, fps, warm) => {
  const scene = new T.Scene()
  scene.background = new T.Color('#9fd0f5')
  scene.fog = new T.Fog('#9fd0f5', 40, 90)
  scene.add(new T.HemisphereLight('#ffffff', '#8a8070', 1.6))
  const sun = new T.DirectionalLight('#fff4dc', 1.6); sun.position.set(8, 20, 12); scene.add(sun)
  const ground = new T.Mesh(new T.PlaneGeometry(200, 200), new T.MeshLambertMaterial({ color: '#c9c2b4' })); ground.rotation.x = -Math.PI / 2; scene.add(ground)
  // The hub plaza's stone underfoot. A stand-in player, root at y 3 (as a Roblox R6 rig).
  const box = (w, h, d, x, y, z, c) => { const m = new T.Mesh(new T.BoxGeometry(w, h, d), new T.MeshLambertMaterial({ color: c })); m.position.set(x, y, z); scene.add(m) }
  box(2, 2, 1, 0, 3, 0, '#2f6fd6'); box(1, 2, 1, -0.5, 1, 0, '#253a5e'); box(1, 2, 1, 0.5, 1, 0, '#253a5e'); box(1, 2, 1, -1.5, 3, 0, '#f5c99b'); box(1, 2, 1, 1.5, 3, 0, '#f5c99b')
  const head = new T.Mesh(new T.SphereGeometry(0.62, 24, 16), new T.MeshLambertMaterial({ color: '#f5c99b' })); head.position.set(0, 4.6, 0); scene.add(head)
  const cam = new T.PerspectiveCamera(42, 1, 0.1, 200); cam.position.set(0, 9.5, 13); cam.lookAt(0, 3.4, 0)
  const ROOT = new T.Vector3(0, 3, 0)
  // The rings: two cubic half-circles per ring, each a ribbon facing the camera, core and glow.
  if (look.ring) {
    const r = look.ring, k = r.r * 4 / 3, y = ROOT.y + r.y
    for (const [w, op, glow] of [[r.width, 1, false], [r.width * 2.2, 0.2, true]]) for (const s of [1, -1]) {
      const p0 = new T.Vector3(-r.r, y, 0), p3 = new T.Vector3(r.r, y, 0), p1 = p0.clone().add(new T.Vector3(0, 0, k * s)), p2 = p3.clone().add(new T.Vector3(0, 0, k * s))
      const curve = new T.CubicBezierCurve3(p0, p1, p2, p3), pts = curve.getPoints(16)
      const pos = [], col = [], idx = []
      pts.forEach((p, i) => {
        const t = curve.getTangent(i / 16), side = t.clone().cross(cam.position.clone().sub(p)).normalize().multiplyScalar(w / 2)
        const c = colorAt(r.colors, i / 16)
        for (const q of [p.clone().sub(side), p.clone().add(side)]) { pos.push(q.x, q.y, q.z); col.push(c.r * op, c.g * op, c.b * op) }
        if (i) idx.push(i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2)
      })
      const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new T.Float32BufferAttribute(col, 3)); g.setIndex(idx)
      scene.add(new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, transparent: true, blending: glow ? T.AdditiveBlending : T.NormalBlending, depthWrite: false, side: T.DoubleSide })))
    }
  }
  const ems = look.emit.map((e) => ({ e, acc: 0, parts: [], map: texCache[e.tex] ??= tex(e.tex) }))
  const dt = 1 / fps
  const step = () => {
    for (const em of ems) {
      const e = em.e
      em.acc += e.rate * dt
      while (em.acc >= 1) {
        em.acc -= 1
        const s = e.spread * Math.PI / 180
        const dir = new T.Vector3(0, 1, 0).applyEuler(new T.Euler((rnd() * 2 - 1) * s, 0, (rnd() * 2 - 1) * s))
        const mat = new T.SpriteMaterial({ map: em.map, transparent: true, depthWrite: false, blending: e.light >= 0.75 ? T.AdditiveBlending : T.NormalBlending })
        const sp = new T.Sprite(mat); scene.add(sp)
        em.parts.push({ sp, pos: ROOT.clone().add(new T.Vector3(...e.at)), vel: dir.multiplyScalar(range(e.speed)), age: 0, life: range(e.life), rot: rnd() * Math.PI * 2, spin: (rnd() * 2 - 1) * e.spin * Math.PI / 180 })
      }
      for (const p of em.parts) {
        p.age += dt
        p.vel.add(new T.Vector3(...e.accel).multiplyScalar(dt)).multiplyScalar(Math.pow(2, -e.drag * dt))
        p.pos.addScaledVector(p.vel, dt); p.rot += p.spin * dt
      }
      em.parts = em.parts.filter((p) => { if (p.age < p.life) return true; scene.remove(p.sp); p.sp.material.dispose(); return false })
      for (const p of em.parts) {
        const f = p.age / p.life, sz = lerp(e.size[0], e.size[1], f), c = colorAt(e.colors, f)
        // LightEmission: 0.75 and up drawn as added light, below as plain colour.
        const op = 1 - fade(f)
        p.sp.position.copy(p.pos); p.sp.scale.set(sz, sz, 1)
        p.sp.material.color.copy(c); p.sp.material.opacity = op; p.sp.material.rotation = p.rot
      }
    }
  }
  for (let i = 0; i < warm * fps; i++) step()
  const out = []
  for (let i = 0; i < frames; i++) { step(); renderer.render(scene, cam); out.push(renderer.domElement.toDataURL('image/png')) }
  return out
}
window.ready = true
</script></body></html>`
writeFileSync(join(dir, 'index.html'), page)

const server = createServer((q, r) => {
  const f = join(dir, decodeURIComponent(q.url.split('?')[0]).replace(/^\/$/, '/index.html'))
  let body
  try { body = readFileSync(f) } catch { r.writeHead(404); r.end(); return }
  r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : 'text/html' }); r.end(body)
}).listen(0)
const port = server.address().port
const { chromium } = createRequire(import.meta.url)('playwright')
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM, args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] })
const tab = await browser.newPage({ viewport: { width: SIZE, height: SIZE } })
await tab.goto(`http://localhost:${port}/`)
await tab.waitForFunction(() => window.ready)
for (const id of ids) {
  const frames = await tab.evaluate(([l, n, fps]) => window.play(l, n, fps, 2.5), [looks[id], Math.round(SECONDS * FPS), FPS])
  const fdir = join(ROOT, 'build', `aura-${id}-frames`)
  rmSync(fdir, { recursive: true, force: true }); mkdirSync(fdir, { recursive: true })
  frames.forEach((d, i) => writeFileSync(join(fdir, `${String(i).padStart(3, '0')}.png`), Buffer.from(d.split(',')[1], 'base64')))
  copyFileSync(join(fdir, `${String(Math.floor(frames.length / 2)).padStart(3, '0')}.png`), join(ROOT, 'build', `aura-${id}.png`))
  // A label strip under the picture: the aura's name, tier and odds come from the menu, not here.
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', join(fdir, '%03d.png'), '-vf', 'split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer', '-loop', '0', join(ROOT, 'build', `aura-${id}.gif`)])
  console.log(`aura-${id}.gif: ${frames.length} frames`)
}
await browser.close(); server.close()
