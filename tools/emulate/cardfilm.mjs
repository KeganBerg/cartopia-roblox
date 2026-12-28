// Draws a prize card's film (build/cardfilm-<id>.json from cardfilm.luau), frame by frame:
//   node tools/emulate/cardfilm.mjs <web repo> build/cardfilm-<id>.json <out folder> [every] [from] [to]
// SIZE=744x290 is the card's window; WINDOW=<x>,<y>,<w>,<h> of a bigger SIZE puts the picture
// there and draws the rest of the screen round it, as the game's camera does.
import { mkdirSync, readFileSync, writeFileSync, copyFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, file, out, every = '1', from = '0', to = '99999'] = process.argv.slice(2)
const [W, H] = (process.env.SIZE ?? '744x290').split('x').map(Number)
const win = process.env.WINDOW ? process.env.WINDOW.split(',').map(Number) : [0, 0, W, H]
const S = JSON.parse(readFileSync(file, 'utf8'))
const all = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8'))
S.meshes = {}
for (const p of [...S.parts, ...S.car]) if (p.mesh && all[p.mesh]) S.meshes[p.mesh] = all[p.mesh]
S.textures = {}
for (const list of [S.parts, S.car]) for (const p of list) for (const t of [p.texture, ...(Array.isArray(p.patterns) ? p.patterns : [])]) if (t?.image) try { S.textures[t.image] = 'data:image/png;base64,' + readFileSync(join(ROOT, 'build/textures', t.image + '.png')).toString('base64') } catch {}
S.lights = []
const dir = join(resolve(web), '.rbx-preview', 'film' + process.pid)
mkdirSync(dir, { recursive: true }); mkdirSync(out, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f))
writeFileSync(join(dir, 'scene.js'), 'window.WIN=' + JSON.stringify(win) + ';window.SCENE=' + JSON.stringify(S))
// The page is render.mjs's own (the same parts, materials and signs), kept open and moved.
let page = /const PAGE = `([\s\S]*?)`\n/.exec(readFileSync(join(ROOT, 'tools/emulate/render.mjs'), 'utf8'))[1]
page = Function('return `' + page.replace(/`/g, '\\`') + '`')()
const cut = page.indexOf('renderer.render(scene, cam)')
page = page.slice(0, cut).replace("import * as T from 'three'", "import * as T from 'three'\nconst baseFog = null").replace('new T.WebGLRenderer({ antialias: true', 'new T.WebGLRenderer({ antialias: true') + `
const look = S.look
const col = (h) => new T.Color(h.startsWith('#') ? h : '#' + h)
const dark = !!S.beam
scene.background = col(look.sky ?? look.fog)
scene.fog = new T.Fog(look.fog, look.fogStart, look.fogEnd)
renderer.toneMappingExposure = 1.15 * 2 ** ((look.exposure ?? 0) + (look.lift ?? 0))
renderer.domElement.style.filter = 'saturate(' + (1.15 + (look.saturation ?? 0)) + ') contrast(' + (1 + (look.contrast ?? 0) * 0.6) + ')'
hemi.color = col(look.ambient); hemi.groundColor = col(look.ground ?? look.ambient).multiplyScalar(0.6); hemi.intensity = look.hemi ?? 1.5
sun.shadow.mapSize.set(2048, 2048)
// (Indoors only the car throws a shadow: the light comes down through the roof.)
if (look.open) scene.traverse((m) => { if (m.isMesh) m.castShadow = false })
if (look.sun) { sun.color = col(look.sun); sun.intensity = (look.sunPower ?? 3) * (look.moon ?? 1) } else sun.visible = false
Object.assign(sun.shadow.camera, { left: -110, right: 110, top: 110, bottom: -110, near: 10, far: 700 }); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05
// The car: a group of its own meshes, moved by hand.
const carRoot = new T.Group(); scene.add(carRoot)
const before = new Set(scene.children)
addParts({ add: (o) => { (o.userData.of = o); carRoot.add(o) } }, S.car.map((p, i) => ({ ...p })))
// (Each car part's meshes in order: a part, then its decals and patterns. Marked by counting.)
const owner = []
{ let k = -1; carRoot.clear(); for (let i = 0; i < S.car.length; i++) { const g = new T.Group(); g.matrixAutoUpdate = false; addParts(g, [S.car[i]]); carRoot.add(g); owner.push(g) } }
carRoot.traverse((m) => { if (m.isMesh && m.material && !Array.isArray(m.material)) { m.material.roughness = Math.min(m.material.roughness ?? 1, 0.42); m.material.metalness = Math.max(m.material.metalness ?? 0, 0.15) } })
// The nearest few lamps are the ones lit (WebGL has room for a few): moved to them each frame.
const POOL = S.lamps?.length ? 9 : 0
const pool = [...Array(POOL)].map(() => { const l = new T.PointLight('#fff', 0, 40, 1.3); scene.add(l); return l })
const beam = S.beam ? new T.SpotLight(S.beam, 900, 170, 0.5, 0.7, 1.25) : null
if (beam) { beam.castShadow = true; beam.shadow.mapSize.set(1024, 1024); beam.shadow.bias = -0.002; scene.add(beam, beam.target) }
const key = S.key ? new T.PointLight('#fff4e6', S.key * (look.lamps ?? 1) * 120, 26, 1.3) : null
if (key) scene.add(key)
const soft = (() => { const cv = document.createElement('canvas'); cv.width = cv.height = 128; const g = cv.getContext('2d'); const r = g.createRadialGradient(64, 64, 0, 64, 64, 64); r.addColorStop(0, 'rgba(255,255,255,1)'); r.addColorStop(0.18, 'rgba(255,255,255,.55)'); r.addColorStop(0.5, 'rgba(255,255,255,.14)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, 128, 128); return new T.CanvasTexture(cv) })()
const flare = beam ? new T.Sprite(new T.SpriteMaterial({ map: soft, color: S.beam, blending: T.AdditiveBlending, depthWrite: false, transparent: true, fog: false, toneMapped: false })) : null
if (flare) scene.add(flare)
const puffs = [], bits = []
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const m4 = (t) => new T.Matrix4().set(t[3], t[4], t[5], t[0], t[6], t[7], t[8], t[1], t[9], t[10], t[11], t[2], 0, 0, 0, 1)
const V = (a) => new T.Vector3(...a)
if (look.skyTop) { const g = new T.SphereGeometry(2600, 32, 24); const cs = []; const a = col(look.sky), b = col(look.skyTop); const pa = g.attributes.position; for (let i = 0; i < pa.count; i++) { const h = pa.getY(i) / 2600; const c = a.clone().lerp(b, Math.min(1, Math.max(0, h * 1.9)) ** 0.7); cs.push(c.r, c.g, c.b) } g.setAttribute('color', new T.Float32BufferAttribute(cs, 3)); const m = new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, side: T.BackSide, fog: false, toneMapped: false, depthWrite: false })); m.renderOrder = -2; m.onBeforeRender = () => {}; scene.add(m); window.DOME = m }
cam.near = 0.4; cam.far = look.far ?? 3000
const WINR = window.WIN
if (S.sun) 0
function effects(f, dt) {
  // Sparks off the rails, smoke off sliding tyres, a trail in the air: the emitters' stand-ins.
  const P = V(f.p), X = V(f.x), Y = V(f.y), Z = V(f.z), vel = V(f.v)
  const wheel = (k, dy = 0.1) => P.clone().addScaledVector(X, S.wheels[k][0]).addScaledVector(Z, S.wheels[k][2]).addScaledVector(Y, dy)
  if (S.sparks && f.speed > 6) for (const k of [0, 1, 2, 3]) for (let n = 0; n < (f.push < -12 ? 5 : 2); n++) if (rnd() < 0.55) bits.push({ p: wheel(k), v: vel.clone().multiplyScalar(0.35 + rnd() * 0.4).add(new T.Vector3((rnd() - 0.5) * 16, 4 + rnd() * 14, (rnd() - 0.5) * 16)), t: 0, life: 0.25 + rnd() * 0.35 })
  if (S.smoke && !f.air && (f.slip > 9 || f.hit > 0.5 || (S.spray && f.speed > 16))) for (const k of [2, 3]) for (let n = 0; n < 2; n++) if (rnd() < (f.rate ?? 1) * 1.05) puffs.push({ p: wheel(k, 0.7), v: vel.clone().multiplyScalar(0.2).add(new T.Vector3((rnd() - 0.5) * 7, 2 + rnd() * 3, (rnd() - 0.5) * 7)), t: 0, life: 1.1 + rnd() * 1.1, size: 2.6, grow: 10, a: Math.min(0.46, Math.max(S.spray ? 5 : 0, Math.max(f.slip, f.hit * 30) - 6) * 0.02), c: S.smoke })
  // Rubber on the road behind sliding back wheels (the game's flat Trails).
  for (const k of [2, 3]) { const c = wheel(k, 0.06); const on = S.smoke && !f.air && f.slip > 9; const was = marks[k]; if (on && was && was.distanceTo(c) < 6) { const d = c.clone().sub(was), r = new T.Vector3(d.z, 0, -d.x).normalize().multiplyScalar(0.62); if (d.lengthSq() > 0.01) { const g = new T.BufferGeometry().setFromPoints([was.clone().add(r), was.clone().sub(r), c.clone().add(r), c.clone().sub(r)]); g.setIndex([0, 2, 1, 1, 2, 3]); const m = new T.Mesh(g, markMat); m.frustumCulled = false; scene.add(m) } } marks[k] = on ? c : null }
  if (S.trail) for (const s of [-1, 1]) puffs.push({ p: P.clone().addScaledVector(X, s * 4.4).addScaledVector(Y, 2.6).addScaledVector(Z, -7), v: vel.clone().multiplyScalar(0.02), t: 0, life: 1.1, size: 1.1, grow: 1.6, a: 0.3, c: S.trail })
  for (const l of [puffs, bits]) for (let i = l.length - 1; i >= 0; i--) { const q = l[i]; q.t += dt; if (q.t > q.life) { q.s && scene.remove(q.s); l.splice(i, 1); continue } if (l === bits) q.v.y -= 60 * dt; else q.v.multiplyScalar(1 - 1.6 * dt); q.p.addScaledVector(q.v, dt) }
}
function draw() {
  for (const q of puffs) { if (!q.s) { q.s = new T.Sprite(new T.SpriteMaterial({ map: soft, color: q.c, depthWrite: false, transparent: true })); scene.add(q.s) } const u = q.t / q.life; q.s.position.copy(q.p); q.s.scale.setScalar((q.size + q.grow * u) * 1.7); q.s.material.opacity = q.a * (1 - u) * Math.min(1, u * 8) }
  for (const q of bits) { if (!q.s) { q.s = new T.Line(new T.BufferGeometry().setFromPoints([new T.Vector3(), new T.Vector3()]), new T.LineBasicMaterial({ color: '#ffc25a', transparent: true, blending: T.AdditiveBlending, fog: false, toneMapped: false })); q.s.frustumCulled = false; scene.add(q.s) } q.s.geometry.setFromPoints([q.p, q.p.clone().addScaledVector(q.v, -0.022)]); q.s.material.opacity = 1 - q.t / q.life }
}
const marks = {}, markMat = new T.MeshBasicMaterial({ color: "#17151a", transparent: true, opacity: 0.55, side: T.DoubleSide, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 })
let last = -1
window.frame = (n) => {
  // (The effects are stepped through every frame between, so a sheet of stills is the film's own.)
  for (let i = Math.max(last + 1, n - 240); i <= n; i++) effects(S.frames[i], (S.frames[i].rate ?? 1) / 60)
  last = n
  const f = S.frames[n]
  f.cfs.forEach((t, i) => { owner[i].matrix.copy(m4(t)); owner[i].matrixWorldNeedsUpdate = true })
  const P = V(f.p), Z = V(f.z), Y = V(f.y)
  if (S.lamps?.length) { const c = P.clone().add(V(f.cam)).multiplyScalar(0.5).addScaledVector(V(f.aim).sub(V(f.cam)).normalize(), 14); const near = S.lamps.map((l) => [(l[0] - c.x) ** 2 + (l[1] - c.y) ** 2 + (l[2] - c.z) ** 2, l]).sort((a, b) => a[0] - b[0]); pool.forEach((l, i) => { const q = near[i]?.[1]; if (!q) return; l.position.set(q[0], q[1], q[2]); l.color.set(q[3]); l.distance = q[4] * 1.5; l.intensity = q[5] * 120 * (look.lamps ?? 1) * Math.max(0, 1 - near[i][0] / near[Math.min(POOL, near.length - 1)][0]) ** 0.5 }) }
  if (key) { const L = new T.Vector3().crossVectors(Y, Z); const q = V(f.cam).sub(P).dot(L) < 0 ? -1 : 1; key.position.copy(P).addScaledVector(L, 10 * q).addScaledVector(Y, 9).addScaledVector(Z, 5) }
  if (beam) { const nose = P.clone().addScaledVector(Z, 8.9).addScaledVector(Y, 2.3); beam.position.copy(nose); beam.target.position.copy(nose).addScaledVector(Z, 40).addScaledVector(Y, -3); const to = V(f.cam).sub(nose); const face = to.clone().normalize().dot(Z); flare.position.copy(nose).addScaledVector(Z, 0.4); flare.material.opacity = Math.max(0, face) ** 1.5 * 0.95; flare.scale.setScalar(9 + 0.035 * to.length() * Math.max(0, face)) }
  if (look.sun) { const d = V(look.sunDir ?? [0.5, 0.7, 0.3]).normalize(); sun.position.copy(P).addScaledVector(d, 300); sun.target.position.copy(P); sun.target.updateMatrixWorld() }
  draw()
  const full = 2 * Math.atan(Math.tan(f.fov * Math.PI / 360) * innerHeight / WINR[3])
  cam.fov = full * 180 / Math.PI; cam.aspect = innerWidth / innerHeight
  cam.position.set(...f.cam); if (window.DOME) window.DOME.position.copy(cam.position); cam.up.set(0, 1, 0); cam.lookAt(V(f.aim)); cam.updateProjectionMatrix()
  const foc = innerHeight / 2 / Math.tan(full / 2)
  const cx = WINR[0] + WINR[2] / 2 - innerWidth / 2, cy = WINR[1] + WINR[3] / 2 - innerHeight / 2
  const q = new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 1, 0), Math.atan(cx / foc))
  cam.quaternion.premultiply(q); cam.rotateX(Math.atan(cy / foc)); cam.rotateZ(f.tilt)
  if (window.AUDITING) return
  renderer.render(scene, cam)
}
// How the car sits in a frame: how much of the picture it fills, how much of it the edges cut off,
// how much of it something stands in front of, where its middle is, and which way it moves.
const AW = 192, AH = Math.round(192 * WINR[3] / WINR[2]), rt = new T.WebGLRenderTarget(AW * 2, AH * 2), px = new Uint8Array(AW * AH * 16)
const white = new T.MeshBasicMaterial({ color: '#fff', fog: false, toneMapped: false, side: T.DoubleSide }), black = new T.MeshBasicMaterial({ color: '#000', fog: false, side: T.DoubleSide })
window.audit = (n) => {
  window.AUDITING = true; window.frame(n); window.AUDITING = false
  const f = S.frames[n], bg = scene.background, fog = scene.fog
  cam.fov = 2 * Math.atan(2 * Math.tan(f.fov * Math.PI / 360)) * 180 / Math.PI; cam.aspect = AW / AH; cam.up.set(0, 1, 0); cam.lookAt(V(f.aim)); cam.rotateZ(f.tilt); cam.updateProjectionMatrix()
  const shown = scene.children.map((c) => c.visible)
  const only = (car) => scene.children.forEach((c, i) => { c.visible = shown[i] && !c.isSprite && !c.isLine && c !== window.DOME && (c === carRoot) === car })
  const read = () => { renderer.readRenderTargetPixels(rt, 0, 0, AW * 2, AH * 2, px); let all = 0, inn = 0, sx = 0, sy = 0, x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9; for (let y = 0; y < AH * 2; y++) for (let x = 0; x < AW * 2; x++) if (px[(y * AW * 2 + x) * 4] > 128) { all++; if (x >= AW / 2 && x < AW * 1.5 && y >= AH / 2 && y < AH * 1.5) { inn++; sx += x; sy += y } x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y) } return { all, inn, x: sx / inn / AW - 0.5, y: sy / inn / AH - 0.5, w: (x1 - x0) / AW, h: (y1 - y0) / AH } }
  scene.background = new T.Color('#000'); scene.fog = null; renderer.setRenderTarget(rt); renderer.shadowMap.enabled = false
  scene.overrideMaterial = white; only(true); renderer.render(scene, cam); const whole = read()
  scene.overrideMaterial = black; only(false); renderer.render(scene, cam); renderer.autoClear = false; scene.background = null; scene.overrideMaterial = white; only(true); renderer.render(scene, cam); const seen = read()
  renderer.autoClear = true; scene.overrideMaterial = null; scene.background = bg; scene.fog = fog; renderer.setRenderTarget(null); renderer.shadowMap.enabled = true
  scene.children.forEach((c, i) => { c.visible = shown[i] })
  const a = V(f.p).project(cam), b = V(f.p).add(V(f.v).multiplyScalar(0.05)).project(cam), c = V(f.p).add(V(f.z).multiplyScalar(8)).project(cam)
  return { n, area: whole.inn / (AW * AH), cut: 1 - whole.inn / Math.max(1, whole.all), hid: 1 - seen.inn / Math.max(1, whole.inn), x: whole.x, y: whole.y, w: whole.w, h: whole.h, go: b.x - a.x, nose: c.x - a.x, slip: f.slip, tilt: f.tilt, shot: f.shot }
}
window.DONE = true
</script></body></html>`
writeFileSync(join(dir, 'scene.html'), page.replace('/*FONTS*/', '').replace('window.FONTS=[]', 'window.FONTS=[];window.BUILDER=[]'))
if (process.env.FONTS) { const { readdirSync } = await import('node:fs'); const fonts = readdirSync(process.env.FONTS).filter((f) => f.endsWith('.ttf')); for (const f of fonts) copyFileSync(join(process.env.FONTS, f), join(dir, f)); writeFileSync(join(dir, 'scene.html'), page.replace('/*FONTS*/', fonts.map((f) => `@font-face{font-family:rbx-${f.slice(0, -4)};src:url(${f})}`).join('')).replace('window.FONTS=[]', 'window.FONTS=' + JSON.stringify(fonts.map((f) => f.slice(0, -4))) + ';window.BUILDER=[]')) }
const server = createServer((q, r) => { try { const f = new URL(q.url, 'http://x').pathname; const b = readFileSync(join(dir, decodeURIComponent(f))); r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : f.endsWith('.ttf') ? 'font/ttf' : 'text/html' }); r.end(b) } catch { r.writeHead(404).end() } })
await new Promise((ok) => server.listen(0, '127.0.0.1', ok))
const { chromium } = req('playwright')
const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const tab = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: +(process.env.DPR ?? 1) })
tab.on('pageerror', (e) => console.error(String(e))); tab.on('console', (m) => m.type() === 'error' && !/404/.test(m.text()) && console.error(m.text()))
await tab.goto(`http://127.0.0.1:${server.address().port}/scene.html`)
await tab.waitForFunction('window.DONE === true', null, { timeout: 300000 })
if (process.env.AUDIT) {
  // AUDIT=1: numbers instead of pictures, one line a frame, then a line a shot.
  const rows = []
  for (let n = +from; n < Math.min(S.frames.length, +to); n += +every) rows.push(await tab.evaluate((k) => window.audit(k), n))
  writeFileSync(join(out, 'audit.json'), JSON.stringify(rows))
  const pc = (x) => String(Math.round(x * 100)).padStart(3)
  for (const k of new Set(rows.map((r) => r.shot))) { const q = rows.filter((r) => r.shot === k); const mean = (g) => q.reduce((a, r) => a + g(r), 0) / q.length; const mx = (g) => Math.max(...q.map(g)); console.log(`shot ${k} at ${(q[0].n / 60).toFixed(1)}s for ${(q.length * +every / 60).toFixed(1)}s | fills ${pc(mean((r) => r.area))}% (${pc(Math.min(...q.map((r) => r.area)))}-${pc(mx((r) => r.area))}) | wide ${pc(mean((r) => r.w))}% | cut off ${pc(mean((r) => r.cut))}% (most ${pc(mx((r) => r.cut))}) | hidden ${pc(mean((r) => r.hid))}% (most ${pc(mx((r) => r.hid))}) | off middle ${pc(mean((r) => r.x))} ${pc(mean((r) => r.y))} | goes ${q.map((r) => r.go > 0.004 ? '>' : r.go < -0.004 ? '<' : '.').join('')} | tilt ${mx((r) => Math.abs(r.tilt)).toFixed(2)}`) }
  await browser.close(); server.close(); process.exit(0)
}
const t0 = Date.now(); let count = 0
for (let n = +from; n < Math.min(S.frames.length, +to); n += +every) {
  await tab.evaluate((k) => window.frame(k), n)
  await tab.screenshot({ path: join(out, String(n).padStart(4, '0') + '.jpg'), type: 'jpeg', quality: 90 })
  count++
}
console.log(`${count} frames, ${((Date.now() - t0) / count).toFixed(0)} ms each`)
await browser.close(); server.close()
