// Draws the storm tools/emulate/stormfx.luau wrote out, as Roblox would: camera-facing textured
// beams, the cloud's sheets, and each emitter's particles scattered at random ages. The ground,
// barn, trees and car are stand-ins for size only.
//   node tools/emulate/stormfx.mjs <dir with three installed> build/stormfx.json out.png [views]
//   COVER=1 also prints how many times over each layer covers the screen
//   views: far,road,near,up,under,air (default: all, two to a row)   SIZE=960x540
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, file, out, want = 'far,road,near,up,under,air'] = process.argv.slice(2)
const [W, H] = (process.env.SIZE || '960x540').split('x').map(Number)
const dir = join(resolve(web), `.storm-fx-${process.pid}`)
mkdirSync(dir, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f))
for (const k of ['stormfunnel', 'stormswirl', 'stormcloud', 'stormrain', 'stormbank', 'stormglow', 'stormpuff', 'smokehaze', 'smoke', 'leaf', 'beam']) copyFileSync(join(ROOT, 'build/auratex', `${k}.png`), join(dir, `${k}.png`))
copyFileSync(resolve(file), join(dir, 'scene.json'))
const VIEWS = { far: [2300, 14, 800, 260, 40], chase: [180, 9, 90, 45, 70], road: [430, 9, 120, 75, 60], mid: [950, 20, 200, 110, 45], near: [150, 7, 60, 40, 70], up: [120, 6, -40, 150, 75], under: [500, 8, -380, 190, 80], air: [900, 420, 700, 130, 50] }
const page = `<!doctype html><body style="margin:0"><canvas id=c width=${W} height=${H}></canvas><script type=module>
import * as T from './three.module.js'
const S = await (await fetch('scene.json')).json()
for (const k of ['parts', 'beams', 'decals', 'emitters']) if (!Array.isArray(S[k])) S[k] = [] // (an empty Lua table is written {})
const R = new T.WebGLRenderer({ canvas: c, preserveDrawingBuffer: true, antialias: true })
R.outputColorSpace = T.LinearSRGBColorSpace; T.ColorManagement.enabled = false
const scene = new T.Scene(), N = S.night
const amb = N ? [0.26, 0.31, 0.42] : [0.86, 0.9, 0.95]
const skyTop = N ? '#0b1230' : '#5f9fd8', skyLow = N ? '#243055' : '#c4dcec'
const lit = (rgb, li) => rgb.map((v, i) => v * (li * amb[i] + (1 - li)))
{ const cv = document.createElement('canvas'); cv.width = 4; cv.height = 256; const g = cv.getContext('2d'), gr = g.createLinearGradient(0, 0, 0, 256); gr.addColorStop(0, skyTop); gr.addColorStop(0.5, skyLow); gr.addColorStop(1, skyLow); g.fillStyle = gr; g.fillRect(0, 0, 4, 256); const m = new T.Mesh(new T.SphereGeometry(9000, 24, 24), new T.MeshBasicMaterial({ map: new T.CanvasTexture(cv), side: T.BackSide, depthWrite: false })); m.renderOrder = -10; scene.add(m) }
scene.add(new T.HemisphereLight(N ? '#5a6a96' : '#eef4ff', N ? '#1a2030' : '#8a8f98', N ? 1.4 : 2.4))
const box = (x, y, z, a, b, d, col, geo) => { const m = new T.Mesh(geo || new T.BoxGeometry(a, b, d), new T.MeshLambertMaterial({ color: col })); m.position.set(x, y, z); scene.add(m); return m }
box(0, -1, 0, 9000, 2, 9000, '#e4e9ef')
box(0, 0.05, 210, 9000, 0.2, 28, '#4a4e55')
box(70, 12, 40, 40, 24, 30, '#9c3328'); box(70, 28, 40, 44, 8, 22, '#565b63')
for (let i = 0; i < 26; i++) { const x = 160 + (i * 137) % 700, z = -500 + (i * 311) % 1100; if (Math.abs(z - 210) < 40) continue; box(x, 14, z, 0, 0, 0, '#2f5a3a', new T.ConeGeometry(8, 28, 8)) }
box(330, 3, 205, 12, 5, 6, '#c22a22')
const tl = new T.TextureLoader(), texs = {}
for (const k of ['stormfunnel', 'stormswirl', 'stormcloud', 'stormrain', 'stormbank', 'stormglow', 'stormpuff', 'smokehaze', 'smoke', 'leaf', 'beam']) { const t = texs[k] = await tl.loadAsync(k + '.png'); t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 4 }
const M = (c) => new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1)
for (const p of S.parts) {
  const geo = p.shape === 'ball' ? new T.SphereGeometry(0.5, 40, 24) : p.shape === 'cyl' ? new T.CylinderGeometry(0.5, 0.5, 1, 16).rotateZ(Math.PI / 2) : new T.BoxGeometry(1, 1, 1)
  const m = new T.Mesh(geo, new T.MeshLambertMaterial({ color: '#' + p.color, transparent: p.clear > 0.001, opacity: 1 - p.clear, depthWrite: p.clear < 0.1 }))
  m.applyMatrix4(M(p.cf).multiply(new T.Matrix4().makeScale(...p.size))); scene.add(m)
}
for (const d of S.decals) {
  const col = lit([...new T.Color('#' + d.color)], 1)
  const m = new T.Mesh(new T.PlaneGeometry(d.size, d.size).rotateX(Math.PI / 2), new T.MeshBasicMaterial({ map: texs[d.pic.key], color: new T.Color(...col), transparent: true, opacity: 1 - d.clear, depthWrite: false }))
  m.applyMatrix4(M(d.cf)); m.position.y -= 0.6; m.userData.layer = 'Under'; scene.add(m)
}
const at = (k, f) => { for (let i = 1; i < k.length; i++) if (f <= k[i][0]) { const a = k[i - 1], b = k[i], w = (f - a[0]) / Math.max(1e-6, b[0] - a[0]); return a.slice(1).map((v, j) => v + (b[j + 1] - v) * w) } return k[k.length - 1].slice(1) }
let seed = 5; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const live = []
for (const e of S.emitters) {
  const n = Math.round(e.rate * (e.life[0] + e.life[1]) / 2), m4 = M(e.cf)
  for (let i = 0; i < n; i++) {
    const f = rnd(), age = f * (e.life[0] + rnd() * (e.life[1] - e.life[0])), v = e.speed[0] + rnd() * (e.speed[1] - e.speed[0]), a = rnd() * 6.283
    let q, dirv
    if (e.box) { q = [(rnd() - 0.5) * e.size[0], (rnd() - 0.5) * e.size[1], (rnd() - 0.5) * e.size[2]]; dirv = [0, 1, 0] }
    else { q = [Math.cos(a) * e.size[0] / 2, (rnd() - 0.5) * e.size[1], Math.sin(a) * e.size[2] / 2]; const s = e.inward ? -1 : 1; dirv = [Math.cos(a) * s, 0, Math.sin(a) * s] }
    const dist = e.drag > 0 ? v * (1 - Math.pow(0.5, e.drag * age)) / (e.drag * 0.693) : v * age
    const pos = new T.Vector3(...q.map((x, j) => x + dirv[j] * dist + e.accel[j] * age * age / 2)).applyMatrix4(m4)
    const t = texs[e.pic ? e.pic.key : 'smokehaze'].clone(); t.needsUpdate = true
    if (e.pic && e.pic.grid) { const fr = Math.min(15, Math.floor(f * 16)); t.repeat.set(0.25, 0.25); t.offset.set((fr % 4) / 4, 1 - (Math.floor(fr / 4) + 1) / 4) }
    const sp = new T.Sprite(new T.SpriteMaterial({ map: t, color: new T.Color(...lit(at(e.color, f), e.li)), opacity: 1 - at(e.clear, f)[0], transparent: true, depthWrite: false, rotation: (e.rot[0] + rnd() * (e.rot[1] - e.rot[0])) * Math.PI / 180 }))
    const s = at(e.psize, f)[0] * 2 / 2; sp.scale.set(s, s, 1); sp.position.copy(pos); sp.userData.layer = e.name.replace(/\d+$/, ''); scene.add(sp)
  }
}
const beams = []
function drawBeams(cam) {
  for (const b of beams) scene.remove(b); beams.length = 0
  for (const b of S.beams) {
    const P = [0, 1, 2, 3].map((i) => new T.Vector3(...(i < 2 ? b.p0 : b.p1)))
    P[1].addScaledVector(new T.Vector3(...b.x0), b.c0); P[2].addScaledVector(new T.Vector3(...b.x1), -b.c1)
    // (Roblox lays a picture down the beam: its top at Attachment0, its bottom at Attachment1; a
    // rising SetTextureOffset slides it toward Attachment0. Seen in Studio, 2026-12-26.)
    const cv = new T.CubicBezierCurve3(...P), 
      // (Far off Roblox draws a beam as one flat quad with only its ends' colour and see-through:
      // seen in Studio from about 850 studs.)
      lod = cam.position.distanceTo(P[0].clone().add(P[3]).multiplyScalar(0.5)) > 850, n = lod ? 1 : Math.max(1, b.seg), A = lod ? 1 : 8, pos = [], uv = [], col = [], idx = []
    for (let i = 0; i <= n; i++) {
      const f = i / n, p = cv.getPoint(f), tan = b.c0 ? cv.getTangent(f) : P[3].clone().sub(P[0]).normalize(), side = tan.clone().cross(cam.position.clone().sub(p)).normalize(), w = b.w0 + (b.w1 - b.w0) * f
      const cc = lit(at(b.color, f), b.li), al = 1 - at(b.clear, f)[0]
      for (let j = 0; j <= A; j++) { const q = p.clone().addScaledVector(side, (j / A - 0.5) * w); pos.push(...q); uv.push(1 - j / A, 1 - f * (b.tl || 1) - b.off); col.push(...cc, al) }
      if (i) for (let j = 0; j < A; j++) { const o = (i - 1) * (A + 1) + j; idx.push(o, o + 1, o + A + 1, o + 1, o + A + 2, o + A + 1) }
    }
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); g.setAttribute('color', new T.Float32BufferAttribute(col, 4)); g.setIndex(idx); g.computeBoundingSphere()
    const m = new T.Mesh(g, new T.MeshBasicMaterial({ map: b.pic ? texs[b.pic.key] : null, vertexColors: true, transparent: true, depthWrite: false, side: T.DoubleSide, blending: b.le > 0.5 ? T.AdditiveBlending : T.NormalBlending }))
    // (Sorted by its middle, like everything else see-through.)
    const mid = g.boundingSphere.center.clone(); mid.addScaledVector(cam.position.clone().sub(mid).normalize(), b.z || 0) // (ZOffset: sorted nearer)
    g.translate(-mid.x, -mid.y, -mid.z); m.position.copy(mid); g.boundingSphere.center.set(0, 0, 0); m.frustumCulled = false; /* (three sorts by it) */ m.userData.layer = b.name; beams.push(m); scene.add(m)
  }
}
window.shot = (v) => { const cam = new T.PerspectiveCamera(v[4], ${W / H}, 1, 20000); cam.position.set(v[0], v[1], v[2]); cam.lookAt(0, v[3], 0); drawBeams(cam); R.render(scene, cam); return c.toDataURL('image/png') }
// How much of the screen each see-through layer covers, added up (1 = once over the whole screen):
// what a phone's graphics chip pays for.
window.cover = (v) => {
  const cam = new T.PerspectiveCamera(v[4], ${W / H}, 1, 20000); cam.position.set(v[0], v[1], v[2]); cam.lookAt(0, v[3], 0); drawBeams(cam)
  const G = R.getContext(), px = new Uint8Array(${W} * ${H} * 4), out = {}, one = new T.Color(1 / 255, 0, 0), was = scene.children.map((o) => o.visible)
  R.setClearColor(0, 1)
  for (const l of new Set(scene.children.map((o) => o.userData.layer).filter(Boolean))) {
    for (const o of scene.children) { o.visible = o.userData.layer === l; if (o.visible) { const m = o.material; o.userData.m = m; o.material = o.isSprite ? new T.SpriteMaterial({ color: one, rotation: m.rotation, blending: T.AdditiveBlending, depthTest: false, depthWrite: false }) : new T.MeshBasicMaterial({ color: one, blending: T.AdditiveBlending, depthTest: false, depthWrite: false, side: T.DoubleSide, transparent: true }) } }
    R.render(scene, cam); G.readPixels(0, 0, ${W}, ${H}, G.RGBA, G.UNSIGNED_BYTE, px)
    let n = 0; for (let i = 0; i < px.length; i += 4) n += px[i]
    out[l] = Math.round(n / (px.length / 4) * 100) / 100
    for (const o of scene.children) if (o.userData.m) { o.material = o.userData.m; delete o.userData.m }
  }
  scene.children.forEach((o, i) => { o.visible = was[i] })
  return out
}
window.ready = true
</script>`
writeFileSync(join(dir, 'index.html'), page)
const srv = createServer((q, r) => { try { const f = q.url === '/' ? 'index.html' : q.url.slice(1); r.setHeader('content-type', f.endsWith('.js') ? 'text/javascript' : f.endsWith('.html') ? 'text/html' : 'application/octet-stream'); r.end(readFileSync(join(dir, f))) } catch { r.statusCode = 404; r.end() } }).listen(0)
const { chromium } = createRequire(import.meta.url)('playwright')
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const p = await b.newPage()
p.on('pageerror', (e) => console.error(e.message))
await p.goto(`http://localhost:${srv.address().port}/`)
await p.waitForFunction('window.ready', null, { timeout: 30000 })
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
if (process.env.COVER) for (const n of want.split(',')) {
  const c = await p.evaluate((v) => window.cover(v), VIEWS[n])
  console.log(`${n} cover ${Object.values(c).reduce((a, x) => a + x, 0).toFixed(1)}: ${Object.entries(c).sort((a, x) => x[1] - a[1]).map(([k, x]) => `${k} ${x}`).join(', ')}`)
}
const names = want.split(','), cols = names.length > 1 ? 2 : 1, tiles = []
for (const [i, n] of names.entries()) tiles.push({ input: Buffer.from((await p.evaluate((v) => window.shot(v), VIEWS[n])).split(',')[1], 'base64'), left: (i % cols) * W, top: Math.floor(i / cols) * H })
await b.close(); srv.close(); rmSync(dir, { recursive: true })
await sharp({ create: { width: cols * W, height: Math.ceil(names.length / cols) * H, channels: 3, background: '#000' } }).composite(tiles).png().toFile(out)
console.log(out)
