// Films what tools/emulate/motions.luau moved: draws every frame with three.js and joins them into a
// video (or, with SHEET=12, a sheet of that many stills, for looking at a move's shape).
//
//   node tools/emulate/film.mjs <folder with three> <scene.json> <out.mp4 or .png> ['{"from":[0,4,16],"at":[0,2.6,0],"fov":32}']
//
// SIZE=1280x720. The scene: parts (tools/emulate/gui.luau partOf), frames (each part's twelve CFrame
// numbers, in the parts' order), fps, and cams if the camera moves.

import { copyFileSync, mkdtempSync, readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { execFileSync } from 'node:child_process'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, sceneFile, out, cam] = process.argv.slice(2)
const [W, H] = (process.env.SIZE ?? '1280x720').split('x').map(Number)
const SHEET = Number(process.env.SHEET ?? 0)
const scene = JSON.parse(readFileSync(sceneFile, 'utf8'))
const camera = cam ? JSON.parse(cam) : { from: [0, 4, 16], at: [0, 2.6, 0], fov: 32 }
const all = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8'))
const meshes = {}
for (const p of scene.parts) if (p.mesh && all[p.mesh]) meshes[p.mesh] = all[p.mesh]
const decals = {}
try {
  JSON.parse(readFileSync(join(ROOT, 'build/avatarfaces/list.json'), 'utf8')).forEach((t, i) => { decals[`rbxassetid://${900000001 + i}`] = 'data:image/png;base64,' + readFileSync(join(ROOT, 'build/avatarfaces', t.file)).toString('base64') })
} catch {}

// (PUFF=smokehaze.png: the dust's picture, drawn by tools/auratex.)
const puff = process.env.PUFF && 'data:image/png;base64,' + readFileSync(process.env.PUFF).toString('base64')

const PAGE = `<!doctype html><style>body{margin:0;overflow:hidden}</style>
<script type="importmap">{"imports":{"three":"./three.module.js"}}</script><script src="scene.js"></script><script type="module">
import * as T from 'three'
const { S, meshes, decals, camera } = window.DATA
const r = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true })
r.setSize(innerWidth, innerHeight); r.toneMapping = T.ACESFilmicToneMapping; r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap
document.body.append(r.domElement)
const w = new T.Scene(); w.background = new T.Color('#a9d2ee')
w.add(new T.HemisphereLight(0xe6f2ff, 0x8a8478, 1.7))
const sun = new T.DirectionalLight(0xfff4e0, 2.3); sun.position.set(8, 22, 14); sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048)
const R = Math.max(12, (S.width || 20) * 0.7); Object.assign(sun.shadow.camera, { left: -R, right: R, top: R, bottom: -R, near: 1, far: 80 }); if (R > 30) { sun.shadow.normalBias = 0.25; sun.position.multiplyScalar(4); sun.shadow.camera.far = 320 } w.add(sun)
const floor = new T.Mesh(new T.PlaneGeometry(400, 400).rotateX(-Math.PI / 2), new T.MeshStandardMaterial({ color: '#c3bdb2', roughness: 0.95 })); floor.receiveShadow = true; w.add(floor)
const lathe = (() => { const p = [new T.Vector2(0, -0.5)], q = 0.2; for (let k = 0; k <= 8; k++) { const a = -Math.PI / 2 + k / 8 * Math.PI / 2; p.push(new T.Vector2(0.5 - q + Math.cos(a) * q, -0.5 + q + Math.sin(a) * q)) } for (let k = 0; k <= 8; k++) { const a = k / 8 * Math.PI / 2; p.push(new T.Vector2(0.5 - q + Math.cos(a) * q, 0.5 - q + Math.sin(a) * q)) } p.push(new T.Vector2(0, 0.5)); return new T.LatheGeometry(p, 32) })()
const ball = new T.SphereGeometry(0.5, 24, 16)
const unit = { Block: new T.BoxGeometry(1, 1, 1), Cylinder: new T.CylinderGeometry(0.5, 0.5, 1, 24).rotateZ(-Math.PI / 2), Ball: ball, ellipsoid: ball, head: lathe }
const geos = {}, tex = {}
for (const [k, u] of Object.entries(decals)) { tex[k] = await new T.TextureLoader().loadAsync(u); tex[k].colorSpace = T.SRGBColorSpace }
const items = S.parts.map((p) => {
  const m = meshes[p.mesh]
  const g = m ? (geos[p.mesh] ??= (() => { const b = new T.BufferGeometry(); b.setAttribute('position', new T.Float32BufferAttribute(m.pos, 3)); b.setIndex(m.idx); b.computeVertexNormals(); return b })()) : unit[p.shape] || unit.Block
  const x = new T.Mesh(g, new T.MeshStandardMaterial({ color: '#' + p.color, roughness: 0.65, transparent: p.transparency > 0, opacity: 1 - (p.transparency || 0) }))
  const scale = m ? p.size.map((v, i) => v / (m.size[i] || 1)) : p.size
  x.castShadow = x.receiveShadow = true; x.matrixAutoUpdate = false
  for (const d of p.decals || []) if (tex[d.texture] && d.face === 'Front') {
    const q = new T.Mesh(new T.PlaneGeometry(1, 1).rotateY(Math.PI).translate(0, 0, -0.503), new T.MeshStandardMaterial({ map: tex[d.texture], color: '#' + d.color, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 }))
    x.add(q)
  }
  w.add(x)
  // (A real MeshPart from an uploaded pack: Roblox's glTF import turned its geometry half round.)
  return { x, scale: (p.imported ? new T.Matrix4().makeRotationY(Math.PI) : new T.Matrix4()).multiply(new T.Matrix4().makeScale(...scale)) }
})
const cam = new T.PerspectiveCamera(camera.fov || 32, innerWidth / innerHeight, 0.1, 500)
cam.position.set(...camera.from); cam.lookAt(...camera.at)
const haze = window.DATA.puff && await new T.TextureLoader().loadAsync(window.DATA.puff); if (haze) haze.colorSpace = T.SRGBColorSpace
const puffs = []
const M = new T.Matrix4()
window.draw = (f) => {
  const row = S.frames[f]
  // A camera that moves (and the sun's shadow with it): S.cams, one { from, at } a frame.
  const c = S.cams && S.cams[f]
  if (c) { cam.position.set(...c.from); cam.lookAt(...c.at); sun.position.set(c.at[0] + 8, c.at[1] + 22, c.at[2] + 14); sun.target.position.set(...c.at); sun.target.updateMatrixWorld(); floor.position.set(c.at[0], 0, c.at[2]) }
  // Dust: S.puffs, a list a frame of { at, size, alpha, turn, colour }.
  const ps = (S.puffs && S.puffs[f]) || []
  while (puffs.length < ps.length) { const q = new T.Sprite(new T.SpriteMaterial({ map: haze, transparent: true, depthWrite: false })); w.add(q); puffs.push(q) }
  puffs.forEach((q, i) => { const p = ps[i]; q.visible = !!p; if (p) { q.position.set(...p.at); q.position.add(cam.position.clone().sub(q.position).setLength(2.5)); q.scale.setScalar(p.size); q.material.opacity = p.alpha; q.material.rotation = p.turn; q.material.color.set(p.colour) } })
  // Pieces that fade: S.fades, a frame's { piece's number (from 0): how far it's faded }.
  for (const [i, k] of Object.entries((S.fades && S.fades[f]) || {})) { const m = items[i].x.material; m.transparent = true; m.opacity = 1 - k; items[i].x.visible = k < 1 }
  items.forEach(({ x, scale }, i) => { const c = row.slice(i * 12, i * 12 + 12); M.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1); x.matrix.multiplyMatrices(M, scale) })
  r.render(w, cam)
}
window.shot = (f) => { window.draw(f); return r.domElement.toDataURL('image/jpeg', 0.93).slice(23) }
window.draw(0); window.READY = true
</script>`

const dir = mkdtempSync(join(tmpdir(), 'film-'))
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) try { copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f)) } catch {}
writeFileSync(join(dir, 'scene.js'), `window.DATA = ${JSON.stringify({ S: scene, meshes, decals, camera, puff })}`)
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
const n = scene.frames.length
const pick = SHEET ? Array.from({ length: SHEET }, (_, i) => Math.floor((i * n) / SHEET)) : Array.from({ length: n }, (_, i) => i)
mkdirSync(join(dir, 'f'))
for (const [i, f] of pick.entries()) writeFileSync(join(dir, 'f', `${String(i).padStart(5, '0')}.jpg`), Buffer.from(await page.evaluate((k) => window.shot(k), f), 'base64'))
await browser.close()
server.close()
const src = join(dir, 'f', '%05d.jpg')
if (SHEET) {
  const cols = Number(process.env.COLS ?? Math.ceil(Math.sqrt(SHEET)))
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', src, '-vf', `tile=${cols}x${Math.ceil(SHEET / cols)}`, '-frames:v', '1', out])
} else {
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(scene.fps), '-i', src, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '17', '-movflags', '+faststart', out])
}
rmSync(dir, { recursive: true })
console.log(`drew ${pick.length} frames -> ${out}`)
