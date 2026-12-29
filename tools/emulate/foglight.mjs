// Draws the fog scenes tools/emulate/foglight.luau wrote out, close to how Roblox would: camera-facing
// textured beams and each bank's puffs. The street, sky and car are stand-ins. (Roblox also fades a
// puff where it meets the ground; here it is cut, and its lights don't light the street.)
//   node tools/emulate/foglight.mjs <dir with three installed> build/foglight.json out.png [night,sunset,noon]
//   OFF=1 leaves the beams out, to compare       SIZE=960x540
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, file, out, want = 'night,sunset,noon'] = process.argv.slice(2)
const [W, H] = (process.env.SIZE || '960x540').split('x').map(Number)
const dir = join(resolve(web), `.fog-${process.pid}`)
mkdirSync(dir, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f))
for (const k of ['foglight', 'stormpuff']) copyFileSync(join(ROOT, 'build/auratex', `${k}.png`), join(dir, `${k}.png`))
copyFileSync(resolve(file), join(dir, 'scene.json'))
writeFileSync(join(dir, 'index.html'), `<!doctype html><canvas id=c width=${W} height=${H}></canvas><script type=module>
import * as T from './three.module.js'
const all = await (await fetch('scene.json')).json()
for (const s of Object.values(all)) for (const k of ['beams', 'puffs', 'lamps']) if (!Array.isArray(s[k])) s[k] = [] // (an empty Lua table is written {})
T.ColorManagement.enabled = false
const R = new T.WebGLRenderer({ canvas: c, preserveDrawingBuffer: true, antialias: true }); R.outputColorSpace = T.LinearSRGBColorSpace
const tl = new T.TextureLoader(), tex = {}
for (const k of ['foglight', 'stormpuff']) { tex[k] = await tl.loadAsync(k + '.png'); tex[k].wrapS = tex[k].wrapT = T.RepeatWrapping }
window.shot = (name) => {
  const S = all[name], scene = new T.Scene(), n = S.night, d = S.dusk, mix = (a, b, k) => new T.Color(a).lerp(new T.Color(b), k)
  const top = mix(mix('#5f9fd8', '#0d1436', n), '#7a5f9a', d), low = mix(mix('#c4dcec', '#2a3560', n), '#f0a070', d)
  const cam = new T.PerspectiveCamera(70, ${W / H}, 0.5, 9000)
  cam.position.set(...S.cam[0]); cam.lookAt(...S.cam[0].map((v, i) => v + S.cam[1][i]))
  { const cv = document.createElement('canvas'); cv.width = 4; cv.height = 256; const g = cv.getContext('2d'), q = g.createLinearGradient(0, 0, 0, 256); q.addColorStop(0, '#' + top.getHexString()); q.addColorStop(0.5, '#' + low.getHexString()); g.fillStyle = q; g.fillRect(0, 0, 4, 256); const m = new T.Mesh(new T.SphereGeometry(8000, 24, 24), new T.MeshBasicMaterial({ map: new T.CanvasTexture(cv), side: T.BackSide, depthWrite: false })); m.position.copy(cam.position); m.renderOrder = -10; scene.add(m) }
  const sun = new T.DirectionalLight(mix(mix('#fff0d8', '#8890e0', n), '#ffb478', d), 2.4 - 1.9 * n); sun.position.set(...S.sun).multiplyScalar(100); scene.add(sun)
  scene.add(new T.HemisphereLight(mix(mix('#dfe8fa', '#4a55a0', n), '#b890c8', d), mix('#998870', '#20203a', n), 1.5 - 0.5 * n))
  scene.fog = new T.Fog(low, 200, 2600)
  const box = (x, y, z, a, b, e, col, basic) => { const m = new T.Mesh(new T.BoxGeometry(a, b, e), basic ? new T.MeshBasicMaterial({ color: col }) : new T.MeshLambertMaterial({ color: col })); m.position.set(x, y, z); scene.add(m) }
  box(0, -1, 0, 9000, 2, 9000, '#dfe6ee'); box(0, 0.03, -250, 36, 0.1, 700, '#565a62')
  for (let i = 0; i < 40; i++) box(0, 0.1, 40 - i * 16, 0.6, 0.1, 7, '#e8c040')
  S.blocks.forEach((b, i) => { box(b.x, b.h / 2, b.z, b.w, b.h, b.d, ['#a85a4a', '#c9b49a', '#7d8ba0', '#8a6a90'][i % 4]); const s = Math.sign(b.x); for (let y = 8; y < b.h - 5; y += 11) for (let k = -1; k < 2; k++) box(b.x - s * (b.w / 2 + 0.1), y, b.z + k * 12, 0.3, 6, 5, n > 0.5 && (i + y + k) % 3 ? '#ffd890' : '#39465c', n > 0.5) })
  for (const l of S.lamps) { box(l[0], l[1] / 2, l[2], 0.6, l[1], 0.6, '#333'); box(...l, 2, 1, 2, n > 0.5 ? '#ffe4b8' : '#ccc', n > 0.5) }
  if (name === 'night') { box(-7, 2.2, -8, 7, 3, 13, '#c22a22'); box(-7, 4.4, -7, 6, 2.4, 7, '#222b38') }
  let seed = 5; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const ambient = mix(mix('#ffffff', '#7f8ac0', n), '#e8c8c0', d)
  for (const p of S.puffs) for (let i = 0; i < 4; i++) {
    const f = rnd(), a = f < 0.3 ? f / 0.3 : f < 0.65 ? 1 : (1 - f) / 0.35
    const m = new T.Sprite(new T.SpriteMaterial({ map: tex.stormpuff, color: new T.Color(...p.color).multiply(new T.Color('#fff').lerp(ambient, p.li)), opacity: p.peak * p.show * a, transparent: true, depthWrite: false, fog: false }))
    const wide = 2 ** -p.squash; m.scale.set(p.size * wide, p.size / wide, 1)
    m.position.set(p.at[0] + (rnd() - 0.5) * p.box, p.at[1], p.at[2] + (rnd() - 0.5) * p.box); m.position.addScaledVector(cam.position.clone().sub(m.position).normalize(), p.z * 0.5)
    scene.add(m)
  }
  if (!${process.env.OFF === '1'}) for (const b of S.beams) {
    const P = new T.Vector3(...b.p0), Q = new T.Vector3(...b.p1), dir = Q.clone().sub(P).normalize(), pos = [], uv = [], col = [], idx = [], N = 20, A = 8
    for (let i = 0; i <= N; i++) { const f = i / N, q = P.clone().lerp(Q, f), side = dir.clone().cross(cam.position.clone().sub(q)).normalize(), w = b.w0 + (b.w1 - b.w0) * f
      let a = 0; for (let k = 1; k < b.a.length; k++) if (f <= b.a[k][0] + 1e-6) { const [x, y] = [b.a[k - 1], b.a[k]]; a = x[1] + (y[1] - x[1]) * (f - x[0]) / (y[0] - x[0]); break }
      for (let j = 0; j <= A; j++) { pos.push(...q.clone().addScaledVector(side, (j / A - 0.5) * w)); uv.push(j / A, 1 - f); col.push(...b.color, a) }
      if (i) for (let j = 0; j < A; j++) { const o = (i - 1) * (A + 1) + j; idx.push(o, o + 1, o + A + 1, o + 1, o + A + 2, o + A + 1) } }
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); g.setAttribute('color', new T.Float32BufferAttribute(col, 4)); g.setIndex(idx)
    const m = new T.Mesh(g, new T.MeshBasicMaterial({ map: tex.foglight, vertexColors: true, transparent: true, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending, fog: false })); m.renderOrder = 5; m.frustumCulled = false; scene.add(m)
  }
  R.render(scene, cam); return c.toDataURL('image/png')
}
window.ready = true
</script>`)
const srv = createServer((q, r) => { try { const f = q.url === '/' ? 'index.html' : q.url.slice(1); r.setHeader('content-type', f.endsWith('.js') ? 'text/javascript' : f.endsWith('.html') ? 'text/html' : 'application/octet-stream'); r.end(readFileSync(join(dir, f))) } catch { r.statusCode = 404; r.end() } }).listen(0)
const { chromium } = createRequire(import.meta.url)('playwright')
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const p = await b.newPage()
p.on('pageerror', (e) => console.error(e.message))
await p.goto(`http://localhost:${srv.address().port}/`)
await p.waitForFunction('window.ready', null, { timeout: 30000 })
const sharp = createRequire(join(ROOT, 'tools/models/package.json'))('sharp')
const names = want.split(','), tiles = []
for (const [i, n] of names.entries()) tiles.push({ input: Buffer.from((await p.evaluate((v) => window.shot(v), n)).split(',')[1], 'base64'), left: 0, top: i * H })
await b.close(); srv.close(); rmSync(dir, { recursive: true })
await sharp({ create: { width: W, height: names.length * H, channels: 3, background: '#000' } }).composite(tiles).png().toFile(out)
console.log(out)
