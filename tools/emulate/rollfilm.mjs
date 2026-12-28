// Draws the Lucky Roll's celebration with the 3D place behind it (client/RollWorld):
//   CASES=level1 SIZE=laptop TIMES=b-1,b0.5 lune run tools/emulate/packopen.luau build/place.rbxl
//   SIZE=1280x720 node tools/emulate/rollfilm.mjs <web repo> level1-laptop <out folder> [part] [parts]
// One JPEG for each of the TIMES, numbered in order; `part` of `parts` draws every parts-th run of
// them, for a film shared between processes. NOGUI=1 leaves the card and the garage off.
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const BUILD = process.env.BUILD ?? join(ROOT, 'build')
const [web, which, out, part = '0', parts = '1'] = process.argv.slice(2)
const [W, H] = (process.env.SIZE ?? '1280x720').split('x').map(Number)
const world = JSON.parse(readFileSync(join(BUILD, `rollworld-${which}.json`), 'utf8'))
// (Lune writes an empty list as {}.)
for (const f of world.frames) for (const k of ['moved', 'tints', 'fades', 'soft']) if (!Array.isArray(f[k])) f[k] = []
if (!Array.isArray(world.pics)) world.pics = []
const every = existsSync(join(BUILD, 'meshes.json')) ? JSON.parse(readFileSync(join(BUILD, 'meshes.json'), 'utf8')) : {}
const S = { parts: [], world, meshes: {}, textures: {}, lights: [] }
const guis = process.env.NOGUI ? null : world.frames.map((f) => JSON.parse(readFileSync(join(BUILD, `packopen-${which}-${f.name}-gui.json`), 'utf8')).nodes)
const wants = (p) => {
  if (p.mesh && every[p.mesh]) S.meshes[p.mesh] = every[p.mesh]
  for (const t of [p.texture, ...(Array.isArray(p.patterns) ? p.patterns : [])]) if (t?.image) try { S.textures[t.image] = 'data:image/png;base64,' + readFileSync(join(BUILD, 'textures', t.image + '.png')).toString('base64') } catch {}
}
world.parts.forEach(wants)
const keys = new Set(world.pics.map((p) => p.key))
const walk = (n) => { if (typeof n.image?.key === 'string' && n.image.key.startsWith('auratex:')) keys.add(n.image.key.slice(8)); (n.viewport?.parts ?? []).forEach(wants); for (const c of Array.isArray(n.children) ? n.children : []) walk(c) }
for (const g of guis ?? []) g.forEach(walk)
S.pics = Object.fromEntries([...keys].filter((k) => existsSync(join(BUILD, 'auratex', k + '.png'))).map((k) => [k, 'data:image/png;base64,' + readFileSync(join(BUILD, 'auratex', k + '.png')).toString('base64')]))

const dir = join(resolve(web), '.rbx-preview', 'roll' + process.pid)
mkdirSync(dir, { recursive: true }); mkdirSync(out, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
const three = dirname(req.resolve('three'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(three, f), join(dir, f))
for (const f of ['postprocessing', 'shaders']) cpSync(join(three, '../examples/jsm', f), join(dir, 'jsm', f), { recursive: true })
writeFileSync(join(dir, 'scene.js'), 'window.SCENE=' + JSON.stringify(S))
let page = /const PAGE = `([\s\S]*?)`\n/.exec(readFileSync(join(ROOT, 'tools/emulate/render.mjs'), 'utf8'))[1]
page = Function('return `' + page.replace(/`/g, '\\`') + '`')()
const cut = page.indexOf('renderer.render(scene, cam)')
const guiAt = page.indexOf('// Screens: ScreenGui frames'), guiEnd = page.indexOf('if (S.gui) {', guiAt)
const mine = `
{ const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = 'https://fonts.googleapis.com/css2?family=Luckiest+Guy&display=block'; document.head.append(l); await new Promise((r) => { l.onload = l.onerror = r }); await document.fonts.load("40px 'Luckiest Guy'") }
const look = S.world.look
scene.background = new T.Color('#' + look.fog)
scene.fog = new T.Fog('#' + look.fog, look.fogStart, look.fogEnd)
renderer.shadowMap.enabled = false
renderer.toneMappingExposure = 1.05 * 2 ** look.exposure
for (const o of [...scene.children]) if (o.isLight) scene.remove(o)
scene.add(new T.AmbientLight('#' + look.ambient, 2.1))
const key = new T.DirectionalLight('#c8c4ff', 1.6 * look.brightness); key.position.set(0.35, 0.8, 0.45); scene.add(key)
// What moves gets a frame of its own; the rest is one still scene.
const moving = new Set(S.world.frames.flatMap((f) => [...f.moved, ...f.tints, ...f.fades].map((m) => m[0])))
const M = (c) => new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1)
const own = new Map()
addParts(scene, S.world.parts.filter((p, i) => !moving.has(i)))
for (const i of moving) { const g = new T.Group(); g.matrixAutoUpdate = false; addParts(g, [S.world.parts[i]]); scene.add(g); own.set(i, { g, back: M(S.world.parts[i].cf).invert() }) }
// (Neon isn't shaded or toned down: it's its own colour, brighter than white for the glow to catch.)
scene.traverse((m) => { for (const q of m.isMesh ? [].concat(m.material) : []) if (q.emissiveIntensity > 0.5 && q.emissive?.getHex()) q.userData.neon = true })
const maps = {}
for (const [k, u] of Object.entries(S.pics)) { const t = await new T.TextureLoader().loadAsync(u); t.colorSpace = T.SRGBColorSpace; maps[k] = t }
const soft = S.world.pics.map((p) => {
  if (p.board) { const s = new T.Sprite(new T.SpriteMaterial({ map: maps[p.key], transparent: true, depthWrite: false, fog: false, toneMapped: false })); s.scale.set(p.w, p.h, 1); scene.add(s); return s }
  const m = new T.Mesh(new T.PlaneGeometry(p.w, p.h).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ map: maps[p.key], transparent: true, depthWrite: false, side: T.DoubleSide, toneMapped: false })); m.matrixAutoUpdate = false; scene.add(m); return m
})
const composer = new EffectComposer(renderer)
composer.addPass(new RenderPass(scene, cam))
composer.addPass(new UnrealBloomPass(new T.Vector2(W / 2, H / 2), 0.42 * look.bloom, 0.5, 0.86))
composer.addPass(new OutputPass())
renderer.domElement.style.filter = 'saturate(' + (1.05 + look.saturation) + ') contrast(' + (1 + look.contrast * 0.6) + ')'
`
const tail = `
const blobs = {}
for (const [k, u] of Object.entries(S.pics)) { blobs[k] = URL.createObjectURL(await (await fetch(u)).blob()); const i = new Image(); i.src = blobs[k]; await i.decode(); (window.HELD ??= []).push(i); (S.images ??= {})['auratex:' + k] = blobs[k]; (S.imageSize ??= {})['auratex:' + k] = [i.naturalWidth, i.naturalHeight] }
let at = -1
window.frame = (n, nodes) => {
  for (let i = at + 1; i <= n; i++) {
    const f = S.world.frames[i]
    for (const [k, ...c] of f.moved) { const o = own.get(k); o.g.matrix.copy(M(c)).multiply(o.back); o.g.matrixWorldNeedsUpdate = true }
    for (const [k, c] of f.tints) own.get(k).g.traverse((m) => { if (m.isMesh) for (const q of [].concat(m.material)) { q.color?.set('#' + c); if (q.emissive?.getHex()) q.emissive.set('#' + c) } })
    for (const [k, t] of f.fades) own.get(k).g.traverse((m) => { if (m.isMesh) for (const q of [].concat(m.material)) { q.transparent = t > 0; q.opacity = 1 - t; m.visible = t < 0.99 } })
  }
  at = n
  const f = S.world.frames[n]
  f.soft.forEach(([t, c, ...cf], i) => { const s = soft[i]; s.material.opacity = 1 - t; s.material.color.set('#' + c); s.visible = t < 0.99; if (s.isSprite) s.position.set(cf[0], cf[1], cf[2]); else { s.matrix.copy(M(cf)); s.matrixWorldNeedsUpdate = true } })
  M(f.cam).decompose(cam.position, cam.quaternion, cam.scale)
  cam.fov = f.fov; cam.aspect = W / H; cam.near = 0.5; cam.far = 4000; cam.updateProjectionMatrix()
  composer.render()
  ui.replaceChildren()
  for (const [k] of (nodes ?? []).map((k, i) => [k, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])) draw(k)
  return Promise.all([...document.images].map((i) => i.decode().catch(() => 0))).then(() => new Promise((r) => requestAnimationFrame(r)))
}
await document.fonts.ready
window.DONE = true
</script></body></html>`
page = page.slice(0, cut).replace("import * as T from 'three'", "import * as T from 'three'\nimport { EffectComposer } from './jsm/postprocessing/EffectComposer.js'\nimport { RenderPass } from './jsm/postprocessing/RenderPass.js'\nimport { UnrealBloomPass } from './jsm/postprocessing/UnrealBloomPass.js'\nimport { OutputPass } from './jsm/postprocessing/OutputPass.js'") + mine + page.slice(guiAt, guiEnd) + tail
page = page.replace('/*FONTS*/', '').replace('window.FONTS=[]', "window.FONTS=['LuckiestGuy']").replaceAll("'rbx-' + p.text.font", '"\'Luckiest Guy\'"')
// (The prize's own picture is the same in every frame: drawn once.)
page = page.replace('function picture(v, w, h) {', 'const drawn = new Map()\nfunction picture(v, w, h) { const k = [w, h, v.parts.length, v.cam.cf].join(); if (!drawn.has(k)) drawn.set(k, pictured(v, w, h)); return drawn.get(k) }\nfunction pictured(v, w, h) {')
writeFileSync(join(dir, 'scene.html'), page)
const server = createServer((q, r) => { try { const f = decodeURIComponent(new URL(q.url, 'http://x').pathname); const b = readFileSync(join(dir, f)); r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : 'text/html' }); r.end(b) } catch { r.writeHead(404).end() } })
await new Promise((ok) => server.listen(0, '127.0.0.1', ok))
const { chromium } = req('playwright')
const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
const tab = await browser.newPage({ viewport: { width: W, height: H } })
tab.on('pageerror', (e) => { console.error(String(e)); process.exit(1) }); tab.on('console', (m) => m.type() === 'error' && !/404/.test(m.text()) && console.error(m.text())); tab.on('response', (r) => r.status() === 404 && !r.url().endsWith('.ico') && console.error('missing', r.url()))
await tab.goto(`http://127.0.0.1:${server.address().port}/scene.html`)
await tab.waitForFunction('window.DONE === true', null, { timeout: 60000 })
const t0 = Date.now(), size = Math.ceil(world.frames.length / +parts)
let count = 0
for (let n = size * +part; n < Math.min(world.frames.length, size * (+part + 1)); n++) {
  await tab.evaluate(([k, g]) => window.frame(k, g), [n, guis?.[n]])
  await tab.screenshot({ path: join(out, String(n).padStart(4, '0') + '.jpg'), type: 'jpeg', quality: 92 })
  count++
}
console.log(`${count} frames, ${((Date.now() - t0) / count).toFixed(0)} ms each`)
await browser.close(); server.close()
