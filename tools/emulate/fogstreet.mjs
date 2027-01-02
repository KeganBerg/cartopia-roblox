// Pictures the Velora street tools/emulate/fogstreet.luau wrote out, with its fog: every puff a
// camera-facing picture that fades where it meets something, lit by the hour's light and by the lamps
// near it, as Roblox's particles are.
//   node tools/emulate/fogstreet.mjs <dir with three installed> <scene.json> <out.png>
//   SIZE=1280x720   NOFOG=1 leaves the fog and its light out
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, rmSync } from 'node:fs'
import { createServer } from 'node:http'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const [web, file, out] = process.argv.slice(2)
const [W, H] = (process.env.SIZE || '1280x720').split('x').map(Number)
const dir = join(resolve(web), `.fog-${process.pid}`)
mkdirSync(dir, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(dirname(req.resolve('three')), f), join(dir, f))
for (const k of ['fogbank', 'stormpuff']) copyFileSync(join(ROOT, 'build/auratex', `${k}.png`), join(dir, `${k}.png`))
const S = JSON.parse(readFileSync(resolve(file), 'utf8'))
for (const k of ['puffs', 'lamps']) if (!Array.isArray(S[k]) || process.env.NOFOG && k !== 'lamps') S[k] = []
const all = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8')), meshes = {}
for (const p of S.parts) if (p.mesh && all[p.mesh]) meshes[p.mesh] = all[p.mesh]
writeFileSync(join(dir, 'scene.json'), JSON.stringify({ ...S, meshes }))
writeFileSync(join(dir, 'index.html'), `<!doctype html><canvas id=c width=${W} height=${H}></canvas><script type=module>
import * as T from './three.module.js'
try {
const S = await (await fetch('scene.json')).json(), n = S.night, d = S.dusk
const R = new T.WebGLRenderer({ canvas: c, preserveDrawingBuffer: true, antialias: true })
R.toneMapping = T.NoToneMapping; R.shadowMap.enabled = n < 0.5; R.autoClear = false
const mix = (a, b, k) => new T.Color(a).lerp(new T.Color(b), k)
const cam = new T.PerspectiveCamera(${process.env.VIEW === 'above' || process.env.SCENE === 'town' && process.env.VIEW !== 'road' ? 30 : 70}, ${W / H}, 1, 9000); cam.position.set(...S.cam.from); cam.lookAt(...S.cam.at); cam.updateMatrixWorld()
const scene = new T.Scene()
const top = mix(mix('#4f94dc', '#060b22', n), '#5a5298', d), low = mix(mix('#c4dcf0', '#1b2550', n), '#f2a06c', d)
{ const g = new T.SphereGeometry(7000, 32, 32); const m = new T.Mesh(g, new T.ShaderMaterial({ side: T.BackSide, depthWrite: false, uniforms: { a: { value: top }, b: { value: low } }, vertexShader: 'varying vec3 p; void main(){p=normalize(position); gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'varying vec3 p; uniform vec3 a,b; void main(){ gl_FragColor=vec4(mix(b,a,smoothstep(-.02,.55,p.y)),1.);\\n#include <colorspace_fragment>\\n}' })); m.position.copy(cam.position); m.renderOrder = -1; scene.add(m) }
scene.fog = new T.Fog(low, 300, 5200)
const sun = new T.DirectionalLight(mix(mix('#fff0dc', '#8ea2ff', n), '#ffb070', d), mixn(mixn(2.8, 0.55, n), 2.2, d)); function mixn(a, b, k) { return a + (b - a) * k }
sun.position.copy(cam.position).addScaledVector(new T.Vector3(...S.sun), 600); sun.target.position.copy(cam.position); sun.castShadow = n < 0.5; sun.shadow.mapSize.set(4096, 4096); Object.assign(sun.shadow.camera, { left: -420, right: 420, top: 420, bottom: -420, near: 1, far: 1600 }); sun.shadow.bias = -0.0008; scene.add(sun, sun.target)
const amb = mix(mix('#dfe8fa', '#4a5aa8', n), '#b8a0d0', d); scene.add(new T.HemisphereLight(amb, mix('#8a8070', '#20223c', n), mixn(1.4, 0.75, n)))
if (n > 0.5) for (const l of S.lamps) { const p = new T.PointLight(new T.Color(...l.color).convertSRGBToLinear(), 420, 46, 1.6); p.position.set(l.at[0], l.at[1] - 2, l.at[2]); scene.add(p) }
const wedge = (() => { const v = [[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]], t = [[0,1,2],[0,2,3],[3,2,5],[3,5,4],[0,4,5],[0,5,1],[0,3,4],[1,5,2]], g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(t.flatMap(q => q.flatMap(k => v[k])), 3)); g.computeVertexNormals(); return g })()
const unit = { Wedge: wedge, Block: new T.BoxGeometry(1, 1, 1), Cylinder: new T.CylinderGeometry(.5, .5, 1, 20).rotateZ(-Math.PI / 2), Ball: new T.SphereGeometry(.5, 16, 12) }
const geo = {}, mats = {}
for (const p of S.parts) {
  let g = unit[p.shape] || unit.Block, s = p.size
  if (p.mesh) { const m = S.meshes[p.mesh]; if (!m) continue; g = geo[p.mesh] ??= (() => { let q = new T.BufferGeometry(); q.setAttribute('position', new T.Float32BufferAttribute(m.pos, 3)); q.setIndex(m.idx); q = q.toNonIndexed(); q.computeVertexNormals(); return q })(); s = p.size.map((v, i) => m.size[i] < 1e-4 ? 1 : v / m.size[i]) }
  const k = p.color + p.material + p.transparency
  const m = mats[k] ??= p.material === 'Neon' ? new T.MeshBasicMaterial({ color: '#' + p.color, transparent: p.transparency > 0, opacity: 1 - p.transparency }) : new T.MeshStandardMaterial({ color: '#' + p.color, roughness: p.material === 'Glass' ? 0.15 : p.material === 'Metal' ? 0.45 : 0.9, metalness: p.material === 'Metal' ? 0.3 : 0, transparent: p.transparency > 0, opacity: 1 - p.transparency, side: p.shape === 'Wedge' ? T.DoubleSide : T.FrontSide })
  const o = new T.Mesh(g, m), c = p.cf; o.matrixAutoUpdate = false
  o.matrix.set(c[3] * s[0], c[4] * s[1], c[5] * s[2], c[0], c[6] * s[0], c[7] * s[1], c[8] * s[2], c[1], c[9] * s[0], c[10] * s[1], c[11] * s[2], c[2], 0, 0, 0, 1)
  o.castShadow = o.receiveShadow = true; scene.add(o)
}
const rt = new T.WebGLRenderTarget(${W}, ${H}, { depthTexture: new T.DepthTexture(${W}, ${H}, T.FloatType) }); R.setRenderTarget(rt); R.clear(); R.render(scene, cam); R.setRenderTarget(null); R.clear(); R.render(scene, cam)
// The fog, over it.
const tl = new T.TextureLoader(), tex = {}; for (const k of ['fogbank', 'stormpuff']) { tex[k] = await tl.loadAsync(k + '.png'); tex[k].wrapS = tex[k].wrapT = T.RepeatWrapping }
const air = new T.Scene(), base = { depth: { value: rt.depthTexture }, size: { value: new T.Vector2(${W}, ${H}) } }
const common = 'uniform sampler2D depth; uniform vec2 size; float far(float z){ float q=z*2.-1.; return 2.*9000./(9001.-q*8999.); }'
let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const at = (l, f) => { for (let i = 1; i < l.length; i++) if (f <= l[i][0]) { const [a, b] = [l[i - 1], l[i]]; return a[1] + (b[1] - a[1]) * (f - a[0]) / (b[0] - a[0]) } return l[l.length - 1][1] }
const env = mix(mix('#ffffff', '#4b578c', n), '#d8b0b8', d), list = []
for (const e of S.puffs) {
  const life = (e.life[0] + e.life[1]) / 2, count = Math.max(1, Math.round(e.rate * life)), c = e.cf
  const M = new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1)
  for (let i = 0; i < count; i++) {
    const f = (i + rnd()) / count, v = e.speed[0] + (e.speed[1] - e.speed[0]) * rnd()
    const p = new T.Vector3((rnd() - .5) * e.box[0], (rnd() - .5) * e.box[1], (rnd() - .5) * e.box[2])
    const t1 = (rnd() - .5) * 2 * e.spread * Math.PI / 180, t2 = (rnd() - .5) * 2 * e.spread * Math.PI / 180, go = v * f * life
    p.add(e.down ? new T.Vector3(Math.tan(t1), -1, Math.tan(t2)).multiplyScalar(go) : new T.Vector3(Math.tan(t1), 0, -1).multiplyScalar(go)).applyMatrix4(M)
    const s = at(e.size, f) * (0.9 + 0.2 * rnd()), q = at(e.squash, f), a = (1 - at(e.clear, f)) * e.show
    // (Roblox's Squash: up it is taller and narrower, down wider and lower.)
    const w = s * 2 ** -q, h = s * 2 ** q
    let r = env.clone().multiplyScalar(1); const lit = new T.Color(0, 0, 0)
    if (n > 0.5) for (const l of S.lamps) { const D = Math.hypot(p.x - l.at[0], p.y - l.at[1] + 4, p.z - l.at[2]); const k = Math.max(0, 1 - D / 46) ** 2 * 1.1; lit.add(new T.Color(...l.color).multiplyScalar(k)) }
    r.add(lit); r = new T.Color(1, 1, 1).lerp(r, e.li)
    list.push({ p, w, h, a, z: e.z, le: e.le, tex: e.tex, cell: Math.floor(rnd() * 4), col: new T.Color(...e.color).multiply(r).multiplyScalar(e.bright ?? 1), rot: (e.spin[0] + (e.spin[1] - e.spin[0]) * rnd()) * Math.PI / 180, flip: rnd() < .5 ? -1 : 1 })
  }
}
list.sort((a, b) => b.p.distanceTo(cam.position) - a.p.distanceTo(cam.position))
let order = 0
for (const q of list) {
  const p = q.p.clone().addScaledVector(cam.position.clone().sub(q.p).normalize(), Math.min(q.z, q.p.distanceTo(cam.position) * 0.6))
  const m = new T.Mesh(new T.PlaneGeometry(1, 1), new T.ShaderMaterial({ transparent: true, depthTest: false, depthWrite: false, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor,
    uniforms: { ...base, map: { value: tex[q.tex] }, col: { value: q.col }, a: { value: q.a }, le: { value: q.le }, soft: { value: Math.max(3, q.h * 0.25) }, flip: { value: q.flip }, grid: { value: q.tex === 'fogbank' ? new T.Vector3(.5, .5 * (q.cell % 2), .5 * (q.cell >> 1)) : new T.Vector3(1, 0, 0) } },
    vertexShader: 'varying vec2 u; varying float w; void main(){ u=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); w=gl_Position.w; }',
    fragmentShader: common + 'uniform sampler2D map; uniform vec3 col; uniform float a, le, soft, flip; uniform vec3 grid; varying vec2 u; varying float w; void main(){ vec4 t=texture2D(map, vec2(flip>0.?u.x:1.-u.x,u.y)*grid.x+grid.yz); float D=far(texture2D(depth, gl_FragCoord.xy/size).r); float k=t.a*a*clamp((D-w)/soft,0.,1.)*clamp((w-4.)/14.,0.,1.); gl_FragColor=vec4(t.rgb*col*k, k*(1.-le)); }' }))
  m.position.copy(p); m.quaternion.copy(cam.quaternion); m.rotateZ(q.rot); m.scale.set(q.w, q.h, 1); m.renderOrder = order++; air.add(m)
}
R.render(air, cam)
} catch (e) { console.error(e.stack) }
window.ready = true
</script>`)
const srv = createServer((q, r) => { try { const f = q.url === '/' ? 'index.html' : q.url.slice(1); r.setHeader('content-type', f.endsWith('.js') ? 'text/javascript' : f.endsWith('.html') ? 'text/html' : 'application/octet-stream'); r.end(readFileSync(join(dir, f))) } catch { r.statusCode = 404; r.end() } }).listen(0)
const { chromium } = createRequire(import.meta.url)('playwright')
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const p = await b.newPage()
p.on('pageerror', (e) => console.error(e.message)); p.on('console', (m) => m.type() === 'error' && console.error(m.text().slice(0, 600)))
await p.goto(`http://localhost:${srv.address().port}/`)
await p.waitForFunction('window.ready', null, { timeout: 120000 })
writeFileSync(out, Buffer.from((await p.evaluate(() => document.querySelector('canvas').toDataURL('image/png'))).split(',')[1], 'base64'))
await b.close(); srv.close(); rmSync(dir, { recursive: true })
console.log(out)
