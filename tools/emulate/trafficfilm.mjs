// Draws what tools/emulate/trafficfilm.luau filmed: the city stands still (merged by colour), the
// cars and people move, and lamps that change colour or come on do so on their frame.
//
//   node tools/emulate/trafficfilm.mjs <folder with three and playwright> <scene.json> <out.mp4 or .png>
//
// SIZE=1280x720, NIGHT=1, SHEET=n (stills in one picture), FROM / TO (frames), FOV.

import { copyFileSync, mkdtempSync, readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { execFileSync } from 'node:child_process'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, sceneFile, out] = process.argv.slice(2)
const [W, H] = (process.env.SIZE ?? '1280x720').split('x').map(Number)
const SHEET = Number(process.env.SHEET ?? 0)
const scene = JSON.parse(readFileSync(sceneFile, 'utf8'))
const all = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8'))
const meshes = {}
let boxes = 0
for (const p of scene.parts) if (p.mesh) { if (all[p.mesh]) meshes[p.mesh] = all[p.mesh]; else boxes++ }
if (boxes) console.log(`${boxes} mesh parts have no real mesh here and show as boxes`)

const PAGE = `<!doctype html><style>body{margin:0;overflow:hidden}</style>
<script type="importmap">{"imports":{"three":"./three.module.js"}}</script><script src="scene.js"></script><script type="module">
import * as T from 'three'
const { S, meshes, NIGHT, FOV } = window.DATA
const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true })
r.setSize(innerWidth, innerHeight); r.toneMapping = T.ACESFilmicToneMapping; r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap
document.body.append(r.domElement)
const w = new T.Scene(), sky = new T.Color(NIGHT ? '#1a2340' : '#a9d2ee'); w.background = sky; w.fog = new T.Fog(sky, 500, 1900)
w.add(new T.HemisphereLight(NIGHT ? 0x8fa4d8 : 0xe6f2ff, NIGHT ? 0x2a2c3a : 0x8a8478, NIGHT ? 0.8 : 1.7))
const sun = new T.DirectionalLight(NIGHT ? 0xa9bcf0 : 0xfff4e0, NIGHT ? 0.5 : 2.3); sun.castShadow = true; sun.shadow.mapSize.set(4096, 4096)
Object.assign(sun.shadow.camera, { left: -130, right: 130, top: 130, bottom: -130, near: 1, far: 500 }); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.12; w.add(sun)
const ball = new T.SphereGeometry(0.5, 16, 10)
const wedge = (() => { const g = new T.BufferGeometry(); const v = [[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]]; const f = [0,1,2,0,2,3,3,2,5,3,5,4,0,4,5,0,5,1,0,3,4,1,5,2]; g.setAttribute('position', new T.Float32BufferAttribute(f.flatMap((i) => v[i]), 3)); g.computeVertexNormals(); return g })()
const unit = { Block: new T.BoxGeometry(1, 1, 1), Cylinder: new T.CylinderGeometry(0.5, 0.5, 1, 18).rotateZ(-Math.PI / 2), Ball: ball, ellipsoid: ball, head: ball, Wedge: wedge }
const set = (M, c) => M.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1)
const M = new T.Matrix4(), N = new T.Matrix4()
const mat = (color, t, neon) => neon ? new T.MeshBasicMaterial({ color: '#' + color, toneMapped: false, transparent: t > 0, opacity: 1 - t, depthWrite: t < 0.02 }) : new T.MeshStandardMaterial({ color: '#' + color, roughness: 0.75, transparent: t > 0, opacity: 1 - t, depthWrite: t < 0.02 })
// The city: one instanced mesh for each shape, colour and see-throughness.
const groups = {}
for (const s of S.still) { if (s[6] < 0.98) (groups[s[0] + s[5] + s[6].toFixed(2) + s[7]] ??= []).push(s) }
for (const g of Object.values(groups)) {
  const m = new T.InstancedMesh(unit[g[0][0]] || unit.Block, mat(g[0][5], g[0][6], g[0][7] && NIGHT), g.length)
  g.forEach((s, i) => m.setMatrixAt(i, set(M, s[1]).multiply(N.makeScale(s[2], s[3], s[4]))))
  m.castShadow = g[0][6] < 0.5; m.receiveShadow = true; m.frustumCulled = false; w.add(m)
}
const geos = {}
const items = S.parts.map((p) => {
  const m = meshes[p.mesh]
  const g = m ? (geos[p.mesh] ??= (() => { const b = new T.BufferGeometry(); b.setAttribute('position', new T.Float32BufferAttribute(m.pos, 3)); b.setIndex(m.idx); b.computeVertexNormals(); return b })()) : unit[p.shape] || unit.Block
  const x = new T.Mesh(g, mat(p.color, p.transparency || 0, p.neon))
  x.castShadow = x.receiveShadow = true; x.matrixAutoUpdate = false; x.frustumCulled = false; w.add(x)
  const s = m ? p.size.map((v, i) => v / (m.size[i] || 1)) : p.size
  return { x, scale: (p.imported ? new T.Matrix4().makeRotationY(Math.PI) : new T.Matrix4()).multiply(new T.Matrix4().makeScale(...s)), look: 0 }
})
const changes = S.parts.map(() => [])
for (const l of S.looks) changes[l[1] - 1].push(l)
const cam = new T.PerspectiveCamera(FOV, innerWidth / innerHeight, 0.5, 4000)
window.draw = (f) => {
  const row = S.frames[f], c = S.cams[f]
  cam.position.set(...c.from); cam.lookAt(...c.at)
  sun.position.set(c.at[0] + 90, c.at[1] + 190, c.at[2] + 60); sun.target.position.set(...c.at); sun.target.updateMatrixWorld()
  items.forEach((it, i) => {
    const o = i * 12
    it.x.visible = row[o + 3] !== 0 || row[o + 4] !== 0 || row[o + 5] !== 0
    if (!it.x.visible) return
    it.x.matrix.multiplyMatrices(set(M, row.slice(o, o + 12)), it.scale)
    const list = changes[i]; let k = 0
    while (k < list.length && list[k][0] <= f + 1) k++
    if (k !== it.look) { it.look = k; const l = k ? list[k - 1] : [0, 0, S.parts[i].color, S.parts[i].transparency || 0, S.parts[i].neon]; it.x.material.dispose(); it.x.material = mat(l[2], l[3], l[4]); it.x.visible = l[3] < 0.99 }
    else if (it.x.material.opacity < 0.01) it.x.visible = false
  })
  r.render(w, cam)
}
window.shot = (f) => { window.draw(f); return r.domElement.toDataURL('image/jpeg', 0.93).slice(23) }
window.draw(0); window.READY = true
</script>`

const dir = mkdtempSync(join(tmpdir(), 'film-'))
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) try { copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f)) } catch {}
writeFileSync(join(dir, 'scene.js'), `window.DATA = ${JSON.stringify({ S: scene, meshes, NIGHT: !!process.env.NIGHT, FOV: Number(process.env.FOV ?? 50) })}`)
writeFileSync(join(dir, 'index.html'), PAGE)
const server = createServer((q, r) => {
  const f = q.url === '/' ? 'index.html' : q.url.slice(1)
  try { const body = readFileSync(join(dir, f)); r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : 'text/html' }).end(body) } catch { r.writeHead(404).end() }
})
await new Promise((go) => server.listen(0, '127.0.0.1', go))
const { chromium } = req('playwright')
const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const page = await browser.newPage({ viewport: { width: W, height: H } })
page.on('pageerror', (e) => console.error(String(e)))
await page.goto(`http://127.0.0.1:${server.address().port}/`)
await page.waitForFunction('window.READY === true', null, { timeout: 120000 })
const from = Number(process.env.FROM ?? 0), to = Math.min(Number(process.env.TO ?? 1e9), scene.frames.length)
const n = to - from
const pick = SHEET ? Array.from({ length: SHEET }, (_, i) => from + Math.floor((i * n) / SHEET)) : Array.from({ length: n }, (_, i) => from + i)
mkdirSync(join(dir, 'f'))
const t0 = Date.now()
for (const [i, f] of pick.entries()) writeFileSync(join(dir, 'f', `${String(i).padStart(5, '0')}.jpg`), Buffer.from(await page.evaluate((k) => window.shot(k), f), 'base64'))
await browser.close()
server.close()
const src = join(dir, 'f', '%05d.jpg')
if (SHEET) {
  const cols = Number(process.env.COLS ?? Math.ceil(Math.sqrt(SHEET)))
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', src, '-vf', `tile=${cols}x${Math.ceil(SHEET / cols)}`, '-frames:v', '1', out])
} else {
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(scene.fps), '-i', src, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '18', '-movflags', '+faststart', out])
}
rmSync(dir, { recursive: true })
console.log(`drew ${pick.length} frames in ${Math.round((Date.now() - t0) / 1000)} s -> ${out}`)
