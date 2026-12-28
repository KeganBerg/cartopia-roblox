// Draws the Race menu's films (build/racefilm-<id>.json from racefilms.luau), lit as a ViewportFrame
// is: the Ambient, one light, no shadows, over a painted sky.
//   node tools/emulate/racefilms.mjs <web repo> build/racefilm-<id>.json <out folder>
// DPR=2 for pictures twice the size.
import { mkdirSync, readFileSync, writeFileSync, copyFileSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, file, out] = process.argv.slice(2)
const S = JSON.parse(readFileSync(file, 'utf8'))
const all = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8'))
S.meshes = {}
let missing = 0
for (const p of [...S.parts, ...S.car]) if (p.mesh) { if (all[p.mesh]) S.meshes[p.mesh] = all[p.mesh]; else missing++ }
// (Hair-thin triangles, which this renderer draws as dotted lines across the picture and Roblox doesn't.)
for (const m of Object.values(S.meshes)) {
  if (!m.idx) continue
  const v = (i) => m.pos.slice(i * 3, i * 3 + 3), keep = []
  for (let t = 0; t < m.idx.length; t += 3) {
    const [a, b, c] = [v(m.idx[t]), v(m.idx[t + 1]), v(m.idx[t + 2])]
    const e = [0, 1, 2].map((k) => b[k] - a[k]), f = [0, 1, 2].map((k) => c[k] - a[k]), g = [0, 1, 2].map((k) => c[k] - b[k])
    const area = Math.hypot(e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0])
    const long = Math.max(Math.hypot(...e), Math.hypot(...f), Math.hypot(...g))
    if (long < 8 || area / long > 0.02) keep.push(m.idx[t], m.idx[t + 1], m.idx[t + 2])
  }
  m.idx = keep
}
if (missing) console.log(`${missing} parts have no mesh here (drawn as boxes)`)
S.textures = {}
const image = (f) => { try { return 'data:image/png;base64,' + readFileSync(f).toString('base64') } catch { return null } }
for (const list of [S.parts, S.car]) for (const p of list) for (const t of [p.texture, ...(Array.isArray(p.patterns) ? p.patterns : [])]) if (t?.image) { const u = image(join(ROOT, 'build/textures', t.image + '.png')); if (u) S.textures[t.image] = u }
S.lights = []
// (A ViewportFrame draws no writing on things.)
for (const p of [...S.parts, ...S.car]) delete p.text
S.art = { smoke: image(join(ROOT, 'build/auratex/smoke.png')), glow: image(join(ROOT, 'build/auratex/glow.png')) }
const { w: W, h: H } = S
const dir = join(resolve(web), '.rbx-preview', 'racefilm' + process.pid)
mkdirSync(dir, { recursive: true }); mkdirSync(out, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f))
writeFileSync(join(dir, 'scene.js'), 'window.SCENE=' + JSON.stringify(S))
// The page is render.mjs's own (the same parts and materials), kept open and moved.
let page = /const PAGE = `([\s\S]*?)`\n/.exec(readFileSync(join(ROOT, 'tools/emulate/render.mjs'), 'utf8'))[1]
page = Function('return `' + page.replace(/`/g, '\\`') + '`')()
const cut = page.indexOf('renderer.render(scene, cam)')
page = page.slice(0, cut).replace("import * as T from 'three'", "import * as T from 'three'\nconst baseFog = null") + `
const look = S.look
const three = (h) => new T.Color(h.startsWith('#') ? h : '#' + h)
renderer.shadowMap.enabled = false
renderer.toneMapping = T.ACESFilmicToneMapping; renderer.toneMappingExposure = 1
renderer.domElement.style.filter = 'none'
hemi.visible = false; sun.visible = false; scene.fog = null
scene.traverse((o) => { if (o.isLight) o.visible = false })
{ const cv = document.createElement('canvas'); cv.width = 4; cv.height = 512; const g = cv.getContext('2d'); const q = g.createLinearGradient(0, 0, 0, 512); q.addColorStop(0, look.top); q.addColorStop(0.62, look.low); q.addColorStop(1, look.low); g.fillStyle = q; g.fillRect(0, 0, 4, 512); const t = new T.CanvasTexture(cv); t.colorSpace = T.SRGBColorSpace; scene.background = t }
scene.add(new T.AmbientLight(three(look.ambient), 2.2))
const lamp = new T.DirectionalLight(three(look.light), 2.2); lamp.position.set(-look.dir[0], -look.dir[1], -look.dir[2]); scene.add(lamp)
const m4 = (t) => new T.Matrix4().set(t[3], t[4], t[5], t[0], t[6], t[7], t[8], t[1], t[9], t[10], t[11], t[2], 0, 0, 0, 1)
const owner = S.car.map((p) => { const g = new T.Group(); g.matrixAutoUpdate = false; addParts(g, [p]); scene.add(g); return g })
const marks = (S.marks ?? []).map((q) => { const g = new T.Group(); addParts(g, [q.part]); scene.add(g); return g })
const load = (u) => new Promise((ok) => { if (!u) return ok(null); const t = new T.TextureLoader().load(u, () => ok(t)); t.colorSpace = T.SRGBColorSpace })
const art = { smoke: await load(S.art.smoke), glow: await load(S.art.glow) }
const quads = [...Array(40)].map(() => { const map = art.smoke && art.smoke.clone(); if (map) { map.repeat.set(0.25, 0.25); map.needsUpdate = true } const m = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map, color: three(S.smoke).multiplyScalar(2.4), transparent: true, depthWrite: false, side: T.DoubleSide, toneMapped: false })); m.matrixAutoUpdate = false; scene.add(m); return m })
const blobs = [...Array(4)].map(() => { const m = new T.Mesh(new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ map: art.glow, color: '#000', transparent: true, depthWrite: false, toneMapped: false, polygonOffset: true, polygonOffsetFactor: -2 })); m.matrixAutoUpdate = false; m.visible = false; m.renderOrder = -1; scene.add(m); return m })
cam.near = 0.2; cam.far = 5000
window.frame = (k) => {
  const f = S.frames[k]
  f.cfs.forEach((t, i) => { owner[i].matrix.copy(m4(t)); owner[i].matrixWorldNeedsUpdate = true })
  marks.forEach((g, i) => { g.visible = i < f.laid })
  quads.forEach((m, i) => { const q = f.quads?.[i]; m.visible = !!q; if (!q) return; m.matrix.copy(m4(q.cf)).multiply(new T.Matrix4().makeRotationY(Math.PI)).multiply(new T.Matrix4().makeScale(q.size, q.size, 1)); m.matrixWorldNeedsUpdate = true; m.material.opacity = 1 - q.t; if (m.material.map) m.material.map.offset.set(q.u / 4, 0.75 - q.v / 4) })
  blobs.forEach((m, i) => { const q = f.blobs?.[i]; m.visible = !!q; if (!q) return; m.matrix.copy(m4(q.cf)).multiply(new T.Matrix4().makeScale(q.size[0], 1, q.size[1])); m.matrixWorldNeedsUpdate = true; m.material.opacity = 1 - q.t })
  cam.fov = f.fov; cam.aspect = innerWidth / innerHeight
  m4(f.cam).decompose(cam.position, cam.quaternion, cam.scale); cam.updateProjectionMatrix()
  renderer.render(scene, cam)
}
window.DONE = true
</script></body></html>`
writeFileSync(join(dir, 'scene.html'), page.replace('/*FONTS*/', '').replace('window.FONTS=[]', 'window.FONTS=[];window.BUILDER=[]'))
const server = createServer((q, r) => { try { const f = new URL(q.url, 'http://x').pathname; const b = readFileSync(join(dir, decodeURIComponent(f))); r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : 'text/html' }); r.end(b) } catch { r.writeHead(404).end() } })
await new Promise((ok) => server.listen(0, '127.0.0.1', ok))
const { chromium } = req('playwright')
const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const tab = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: +(process.env.DPR ?? 1) })
tab.on('pageerror', (e) => console.error(String(e))); tab.on('console', (m) => m.type() === 'error' && !/404/.test(m.text()) && console.error(m.text()))
await tab.goto(`http://127.0.0.1:${server.address().port}/scene.html`)
await tab.waitForFunction('window.DONE === true', null, { timeout: 300000 })
const t0 = Date.now()
for (let k = 0; k < S.frames.length; k++) {
  await tab.evaluate((n) => window.frame(n), k)
  await tab.screenshot({ path: join(out, String(S.frames[k].n).padStart(4, '0') + '.jpg'), type: 'jpeg', quality: 90 })
}
console.log(`${S.frames.length} frames, ${((Date.now() - t0) / Math.max(1, S.frames.length)).toFixed(0)} ms each`)
await browser.close(); server.close(); rmSync(dir, { recursive: true, force: true })
