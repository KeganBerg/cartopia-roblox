// Pictures what the game built in the emulator (tools/emulate/*.luau): every part, drawn with
// three.js the way Roblox shapes it (blocks, cylinders along X, balls, meshes stretched to their
// part), plus the screens (ScreenGui) laid over it as HTML when given.
//
//   node tools/emulate/render.mjs <web repo> <scene.json> <out.png> [gui.json]
//   FRAMES=0-59 node tools/emulate/render.mjs <web repo> <film.json> <out>   (a scene with `frames`)
//
// SIZE=390x844 draws at another screen size (1280x800 by default).
//
// Uses the web repo's three.js and Playwright. CHROMIUM=<path> picks the browser.

import { existsSync, readFileSync, readdirSync, writeFileSync, mkdirSync, copyFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'

const HERE = dirname(fileURLToPath(import.meta.url))
const ROOT = resolve(HERE, '../..')

export async function render({ web, scene, out, gui, width = 1280, height = 800, camera }) {
  // Lune writes an empty list as {}.
  if (!Array.isArray(scene.parts)) scene = { ...scene, parts: [] }
  if (scene.lights && !Array.isArray(scene.lights)) scene = { ...scene, lights: [] }
  // One folder per run, so renders running side by side don't swap scenes.
  const dir = join(resolve(web), '.rbx-preview', String(process.pid))
  mkdirSync(dir, { recursive: true })
  const req = createRequire(join(resolve(web), 'package.json'))
  const threeDir = dirname(req.resolve('three'))
  for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(threeDir, f), join(dir, f))
  const meshes = JSON.parse(readFileSync(join(ROOT, 'build/meshes.json'), 'utf8'))
  const used = {}
  for (const p of [...scene.parts, ...(scene.actors ?? []).flat()]) if (p.mesh && meshes[p.mesh]) used[p.mesh] = meshes[p.mesh]
  // Meshes the screens' 3D pictures (ViewportFrames) show.
  const visit = (n) => {
    if (!n || typeof n !== 'object') return
    if (n.viewport?.parts) for (const p of n.viewport.parts) if (p.mesh && meshes[p.mesh]) used[p.mesh] = meshes[p.mesh]
    for (const v of Object.values(n)) if (v && typeof v === 'object') visit(v)
  }
  visit(gui)
  visit(scene.frames)
  // The ground textures parts carry (images build.mjs's export painted).
  const textures = { ...(scene.textures ?? {}) } // (pictures a script passes in: data: URLs, by name)
  const wantTexture = (name) => {
    if (name && !textures[name]) {
      try { textures[name] = 'data:image/png;base64,' + readFileSync(join(ROOT, 'build/textures', `${name}.png`)).toString('base64') } catch {}
    }
  }
  for (const p of scene.parts) wantTexture(p.texture?.image)
  // Custom paint patterns, on any part in the world or a 3D picture.
  const patterns = (n) => {
    if (!n || typeof n !== 'object') return
    if (Array.isArray(n.patterns)) for (const t of n.patterns) wantTexture(t.image)
    for (const v of Object.values(n)) if (v && typeof v === 'object') patterns(v)
  }
  patterns(scene.parts)
  patterns(gui)
  patterns(scene.frames)
  // The townspeople's faces and tee prints, by their stand-in ids (tools/emulate/faces.luau).
  const decals = { ...(scene.decals ?? {}) }
  try {
    const list = JSON.parse(readFileSync(join(ROOT, 'build/avatarfaces/list.json'), 'utf8'))
    list.forEach((t, i) => { decals[`rbxassetid://${900000001 + i}`] = 'data:image/png;base64,' + readFileSync(join(ROOT, 'build/avatarfaces', t.file)).toString('base64') })
  } catch {}
  // The loading screen's pictures (tools/splash/build.mjs), by key.
  const images = {}
  const splashSizes = {}
  try {
    const list = JSON.parse(readFileSync(join(ROOT, 'build/splash/list.json'), 'utf8'))
    const want = new Set()
    const find = (n) => {
      if (!n || typeof n !== 'object') return
      if (n.image?.key) want.add(n.image.key)
      for (const v of Object.values(n)) if (v && typeof v === 'object') find(v)
    }
    find(gui)
    for (const e of list) {
      if (!want.has(e.key)) continue
      const buf = readFileSync(join(ROOT, 'build/splash', e.file))
      images[e.key] = 'data:image/png;base64,' + buf.toString('base64')
      // (Its size from the PNG header: the car sheets are drawn a piece at a time.)
      splashSizes[e.key] = [buf.readUInt32BE(16), buf.readUInt32BE(20)]
    }
  } catch {}
  // The Call Cards' sheets (tools/callcards/build.mjs), as "callcard:sheet-<n>".
  const wantCards = new Set()
  const findCards = (n) => {
    if (!n || typeof n !== 'object') return
    if (typeof n.image?.key === 'string' && n.image.key.startsWith('callcard:')) wantCards.add(n.image.key)
    for (const v of Object.values(n)) if (v && typeof v === 'object') findCards(v)
  }
  findCards(gui)
  for (const key of wantCards) {
    const file = join(ROOT, 'build/callcards', key.slice(9) + '.png')
    if (existsSync(file)) images[key] = 'data:image/png;base64,' + readFileSync(file).toString('base64')
  }
  // The event trophies' frame sheets (tools/trophies/build.mjs), as "trophy:<kind>-<grade>".
  const findTrophies = (n) => {
    if (!n || typeof n !== 'object') return
    if (typeof n.image?.key === 'string' && n.image.key.startsWith('trophy:') && !images[n.image.key]) {
      const file = join(ROOT, 'build/trophies', n.image.key.slice(7) + '.png')
      if (existsSync(file)) images[n.image.key] = 'data:image/png;base64,' + readFileSync(file).toString('base64')
    }
    for (const v of Object.values(n)) if (v && typeof v === 'object') findTrophies(v)
  }
  findTrophies(gui)
  // The soft aura pictures (tools/auratex/build.mjs: rays, glow...), as "auratex:<name>".
  const mapSizes = {}
  const findAura = (n) => {
    if (!n || typeof n !== 'object') return
    if (typeof n.image?.key === 'string' && n.image.key.startsWith('auratex:') && !images[n.image.key]) {
      const file = join(ROOT, 'build/auratex', n.image.key.slice(8) + '.png')
      if (existsSync(file)) {
        const buf = readFileSync(file)
        images[n.image.key] = 'data:image/png;base64,' + buf.toString('base64')
        // (Its size, for a piece of it: client/TapCue cuts the ring into corners and strips.)
        mapSizes[n.image.key] = [buf.readUInt32BE(16), buf.readUInt32BE(20)]
      }
    }
    // (And the Warp menu's world map, tools/worldmap/build.mjs: "worldmap:map".)
    if (typeof n.image?.key === 'string' && n.image.key.startsWith('worldmap:') && !images[n.image.key]) {
      const file = join(ROOT, 'build/worldmap', n.image.key.slice(9) + '.png')
      if (existsSync(file)) {
        const buf = readFileSync(file)
        images[n.image.key] = 'data:image/png;base64,' + buf.toString('base64')
        // (Its size, for the big map's tiles: each drawn with its rim cut off by ImageRect.)
        mapSizes[n.image.key] = [buf.readUInt32BE(16), buf.readUInt32BE(20)]
      }
    }
    for (const v of Object.values(n)) if (v && typeof v === 'object') findAura(v)
  }
  findAura(gui)
  // The HUD's currency icons (tools/icons/build.mjs), as "icons:<file>", with the sheet's size
  // (read from the PNG header) since it isn't 1024 square.
  const imageSize = { ...mapSizes, ...splashSizes }
  const findIcons = (n) => {
    if (!n || typeof n !== 'object') return
    if (typeof n.image?.key === 'string' && n.image.key.startsWith('icons:') && !images[n.image.key]) {
      const file = join(ROOT, 'build/icons', n.image.key.slice(6) + '.png')
      if (existsSync(file)) {
        const buf = readFileSync(file)
        images[n.image.key] = 'data:image/png;base64,' + buf.toString('base64')
        imageSize[n.image.key] = [buf.readUInt32BE(16), buf.readUInt32BE(20)]
      }
    }
    for (const v of Object.values(n)) if (v && typeof v === 'object') findIcons(v)
  }
  findIcons(gui)
  findIcons(scene.frames)
  // The sky's faces (tools/sky/build.mjs) for the step the scene asks for.
  const sky = {}
  if (scene.sky) {
    for (const face of ['Lf', 'Bk', 'Rt', 'Ft', 'Up', 'Dn']) sky[face] = 'data:image/png;base64,' + readFileSync(join(ROOT, 'build/sky', `${scene.sky.season}-${scene.sky.step}-${face}.png`)).toString('base64')
  }
  writeFileSync(join(dir, 'scene.js'), `window.SCENE = ${JSON.stringify({ ...scene, decals, meshes: used, textures, images, imageSize, sky, gui: gui ?? null, camera: camera ?? scene.camera ?? null, topbar: !!process.env.TOPBAR })}`)
  // Sign fonts (TTFs named by Roblox family, e.g. LuckiestGuy.ttf) from FONTS, when given.
  const fonts = []
  if (process.env.FONTS) {
    for (const f of readdirSync(process.env.FONTS)) if (f.endsWith('.ttf')) { copyFileSync(join(process.env.FONTS, f), join(dir, f)); fonts.push(f.slice(0, -4)) }
  }
  // GUI_FONTS=<dir>: Roblox's own Builder Sans (BuilderSans-Regular/Medium/Bold/ExtraBold.otf, from
  // Studio's content/fonts) for screen text, so widths match the game instead of the Figtree stand-in.
  let faces = fonts.map((f) => `@font-face{font-family:rbx-${f};src:url(${f}.ttf)}`).join('')
  const builder = []
  if (process.env.GUI_FONTS) {
    for (const [w, n] of [[400, 'Regular'], [500, 'Medium'], [700, 'Bold'], [800, 'ExtraBold']]) {
      const f = join(process.env.GUI_FONTS, `BuilderSans-${n}.otf`)
      if (!existsSync(f)) continue
      copyFileSync(f, join(dir, `BuilderSans-${n}.otf`))
      faces += `@font-face{font-family:'Builder Sans';font-weight:${w};src:url(BuilderSans-${n}.otf)}`
      builder.push(w)
    }
  }
  writeFileSync(join(dir, 'scene.html'), PAGE.replace('/*FONTS*/', faces).replace('window.FONTS=[]', 'window.FONTS=' + JSON.stringify(fonts) + ';window.BUILDER=' + JSON.stringify(builder)))
  const server = createServer((q, r) => {
    const f = join(dir, decodeURIComponent(new URL(q.url, 'http://x').pathname))
    try {
      const body = readFileSync(f)
      r.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : f.endsWith('.ttf') ? 'font/ttf' : f.endsWith('.otf') ? 'font/otf' : 'text/html' })
      r.end(body)
    } catch {
      r.writeHead(404).end()
    }
  })
  await new Promise((res) => server.listen(0, '127.0.0.1', res))
  const { chromium } = req('playwright')
  const browser = await chromium.launch({ ...(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {}), args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] })
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: +(process.env.DPR ?? 1) })
  page.on('pageerror', (e) => console.error(e))
  page.on('console', (m) => m.type() === 'error' && console.error(m.text()))
  await page.goto(`http://127.0.0.1:${server.address().port}/scene.html`, { timeout: 180000 })
  await page.waitForFunction('window.DONE === true', null, { timeout: 600000 })
  // TEXT_AUDIT=1: every label's letters (and outline) measured against the nearest drawn box
  // around them (card, tile, pill, chip). Too close to an edge (under TEXT_AUDIT_PAD px, default 4)
  // or past it is printed as "TEXT EDGE"; the run exits 1 when any are found. TEXT_DUMP=1 also
  // prints every label's ink box and its room to each side of its box (for measuring layouts).
  if (process.env.TEXT_AUDIT) {
    const pad = +(process.env.TEXT_AUDIT_PAD || 4)
    const bad = await page.evaluate(([pad, dump]) => {
      const out = []
      for (const t of document.querySelectorAll('span[data-label]')) {
        // Letters and numbers only: an emoji's box is the font's, not its picture's.
        if (!/[A-Za-z0-9]/.test(t.textContent) || t.offsetParent === null) continue
        const r = document.createRange(); r.selectNodeContents(t)
        const rects = [...r.getClientRects()]
        if (!rects.length) continue
        const sw = +t.dataset.stroke || 0
        const L = Math.min(...rects.map((q) => q.left)) - sw, R = Math.max(...rects.map((q) => q.right)) + sw
        const fs = parseFloat(t.style.fontSize) || 12
        // Capitals stand ~0.72 of the font size tall; judge top/bottom on that.
        const midY = (Math.min(...rects.map((q) => q.top)) + Math.max(...rects.map((q) => q.bottom))) / 2
        const lines = rects.length
        const half = (fs * 0.72 + (lines - 1) * fs * 1.15) / 2 + sw
        const T0 = midY - half, B0 = midY + half
        let box = t.parentElement
        while (box && !(box.dataset && box.dataset.box)) box = box.parentElement
        if (!box || box.id === 'ui') continue
        const b = box.getBoundingClientRect()
        if (b.width < 8 || b.height < 8) continue
        // Text only "belongs" to a box it overlaps; a label beside a picture isn't measured against it.
        if (R < b.left || L > b.right || B0 < b.top || T0 > b.bottom) continue
        // Across: pad px clear of each side. Up and down (capitals measured, so already snug): half that.
        const room = Math.min(L - b.left, b.right - R, 2 * (T0 - b.top), 2 * (b.bottom - B0)) 
        if (dump) out.push({ dump: true, text: t.textContent, room: { left: Math.round(L - b.left), right: Math.round(b.right - R), top: Math.round(T0 - b.top), bottom: Math.round(b.bottom - B0) }, box: [b.left, b.top, b.width, b.height].map(Math.round), text_box: [L, T0, R - L, B0 - T0].map(Math.round) })
        else if (room < pad) out.push({ text: t.textContent, room: Math.round(room * 10) / 10, box: [b.left, b.top, b.width, b.height].map(Math.round), text_box: [L, T0, R - L, B0 - T0].map(Math.round) })
      }
      return out
    }, [pad, !!process.env.TEXT_DUMP])
    for (const x of bad.filter((x) => x.dump)) console.log(`TEXT ${JSON.stringify(x.text)} ink ${x.text_box} box ${x.box} room ${JSON.stringify(x.room)}`)
    bad.splice(0, bad.length, ...bad.filter((x) => !x.dump))
    for (const x of bad) console.log(`TEXT EDGE ${JSON.stringify(x.text)} room ${x.room}px text ${x.text_box} in box ${x.box}`)
    if (bad.length) process.exitCode = 1
  }
  // CLEAR=1: the screens alone, on nothing (to lay over a film: tools/emulate/cardfilm.mjs).
  if (process.env.CLEAR) await page.addStyleTag({ content: 'canvas{visibility:hidden!important}html,body{background:transparent!important}' })
  // FILMS=<folder>: the moving pictures (client/RaceFilm) from its <id>/<frame>.jpg files
  // (tools/emulate/racefilms.mjs). FILM=<frame> picks which, and FILM=<a>-<b> draws every one from
  // a to b as <out>/<frame>.jpg.
  if (process.env.FILMS) {
    const [a, b] = (process.env.FILM ?? '0').split('-').map(Number)
    const lists = {}
    const put = (n) => page.evaluate(async (pics) => {
      await Promise.all([...document.querySelectorAll('img[data-film]')].map(async (img) => { const u = pics[img.dataset.film]; if (!u) return; img.src = u; await img.decode(); img.style.visibility = 'visible' }))
    }, Object.fromEntries(readdirSync(process.env.FILMS, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => { const list = (lists[d.name] ??= readdirSync(join(process.env.FILMS, d.name)).sort()); return [d.name, 'data:image/jpeg;base64,' + readFileSync(join(process.env.FILMS, d.name, list[n % list.length])).toString('base64')] })))
    if (b) {
      mkdirSync(out, { recursive: true })
      for (let n = a; n < b; n++) { await put(n); await page.screenshot({ path: join(out, String(n).padStart(4, '0') + '.jpg'), type: 'jpeg', quality: 92 }) }
      await browser.close(); server.close()
      return
    }
    await put(a)
  }
  // A film: FRAMES=from-to (or a list) of scene.frames, each written as <out>-<n>.jpg.
  if (scene.frames) {
    const [a, b] = (process.env.FRAMES ?? `0-${scene.frames.length - 1}`).split('-').map(Number)
    for (let i = a; i <= Math.min(b, scene.frames.length - 1); i++) {
      await page.evaluate((n) => window.FRAME(n), i)
      await page.screenshot({ path: `${out}-${String(i).padStart(4, '0')}.jpg`, type: 'jpeg', quality: 92, timeout: 180000 })
    }
  } else await page.screenshot({ path: out, timeout: 180000, omitBackground: !!process.env.CLEAR })
  await browser.close()
  server.close()
}

const PAGE = `<!doctype html><html><head><meta charset="utf-8">
<style>/*FONTS*/html,body{margin:0;overflow:hidden;background:#87b7e0}#ui{position:fixed;inset:0;pointer-events:none;font-family:'Luckiest Guy','Fredoka One','Arial Rounded MT Bold',system-ui,sans-serif}
#ui div{position:absolute;box-sizing:border-box;display:flex;align-items:center;justify-content:center;white-space:nowrap}</style>
<script type="importmap">{"imports":{"three":"./three.module.js"}}</script>
<script src="scene.js"></script><script>window.FONTS=[]</script></head><body><div id="ui"></div>
<script type="module">
import * as T from 'three'
const S = window.SCENE
for (const f of window.FONTS) await document.fonts.load('40px rbx-' + f)
for (const w of window.BUILDER || []) await document.fonts.load(w + " 40px 'Builder Sans'")
const W = innerWidth, H = innerHeight
const renderer = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true })
renderer.setSize(W, H)
renderer.toneMapping = T.ACESFilmicToneMapping
renderer.outputColorSpace = T.SRGBColorSpace
renderer.shadowMap.enabled = true
document.body.prepend(renderer.domElement)
const scene = new T.Scene()
scene.background = new T.Color('#8ec5f0')
scene.fog = new T.Fog('#bcd9f2', 600, 1600)
const hemi = new T.HemisphereLight(0xdfefff, 0x5a6a40, 1.5)
scene.add(hemi)
const sun = new T.DirectionalLight(0xfff4e0, 2.4)
sun.position.set(300, 500, 200); sun.castShadow = true
sun.shadow.mapSize.set(4096, 4096)
Object.assign(sun.shadow.camera, { left: -400, right: 400, top: 400, bottom: -400, near: 10, far: 1500 })
scene.add(sun)
// Roblox's wedge: the full bottom, the full back (+Z) face, and a slope down to the front edge.
const wedgeGeo = (() => {
  const v = [[-0.5, -0.5, -0.5], [0.5, -0.5, -0.5], [0.5, -0.5, 0.5], [-0.5, -0.5, 0.5], [-0.5, 0.5, 0.5], [0.5, 0.5, 0.5]]
  const tris = [[0, 1, 2], [0, 2, 3], [3, 2, 5], [3, 5, 4], [0, 4, 5], [0, 5, 1], [0, 3, 4], [1, 5, 2]]
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(tris.flatMap((t) => t.flatMap((k) => v[k])), 3))
  g.computeVertexNormals()
  return g
})()
// Roblox's corner wedge: the full bottom rising to one point over the +X, -Z corner.
const cornerGeo = (() => {
  const v = [[-0.5, -0.5, -0.5], [0.5, -0.5, -0.5], [0.5, -0.5, 0.5], [-0.5, -0.5, 0.5], [0.5, 0.5, -0.5]]
  const tris = [[0, 2, 1], [0, 3, 2], [1, 2, 4], [0, 1, 4], [2, 3, 4], [3, 0, 4]]
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(tris.flatMap((t) => t.flatMap((k) => v[k])), 3))
  g.computeVertexNormals()
  return g
})()
// Roblox's classic head (SpecialMesh Head): a cylinder with well-rounded top and bottom edges.
const headGeo = (() => {
  const pts = [new T.Vector2(0, -0.5)]
  const r = 0.2
  for (let k = 0; k <= 8; k++) { const a = -Math.PI / 2 + (k / 8) * (Math.PI / 2); pts.push(new T.Vector2(0.5 - r + Math.cos(a) * r, -0.5 + r + Math.sin(a) * r)) }
  for (let k = 0; k <= 8; k++) { const a = (k / 8) * (Math.PI / 2); pts.push(new T.Vector2(0.5 - r + Math.cos(a) * r, 0.5 - r + Math.sin(a) * r)) }
  pts.push(new T.Vector2(0, 0.5))
  return new T.LatheGeometry(pts, 32)
})()
const unit = { head: headGeo, Wedge: wedgeGeo, CornerWedge: cornerGeo, Block: new T.BoxGeometry(1, 1, 1), Cylinder: new T.CylinderGeometry(0.5, 0.5, 1, 28).rotateZ(-Math.PI / 2), Ball: new T.SphereGeometry(0.5, 24, 16), ellipsoid: new T.SphereGeometry(0.5, 24, 16) }
const MAT = { Neon: { emissive: 0.9 }, Metal: { metalness: 0.55, roughness: 0.35 }, Glass: { roughness: 0.1 }, Grass: { roughness: 1 }, Asphalt: { roughness: 1 }, Concrete: { roughness: 0.95 } }
const geoCache = {}
// Ground textures, as Roblox's Texture lays them on a part's top face.
const TEX = {}
const DECAL = {}
for (const [name, url] of Object.entries(S.decals || {})) {
  const t = await new T.TextureLoader().loadAsync(url)
  t.colorSpace = T.SRGBColorSpace
  DECAL[name] = t
}
for (const [name, url] of Object.entries(S.textures || {})) {
  const t = await new T.TextureLoader().loadAsync(url)
  t.colorSpace = T.SRGBColorSpace
  t.wrapS = t.wrapT = T.RepeatWrapping
  TEX[name] = t
}
// Rough stand-ins for the patterns of Roblox's building materials (Brick, WoodPlanks...), one tile
// every 8 studs, so a brick wall reads as brick in the preview too.
const PATTERN = {
  Brick: (g) => { g.fillStyle = '#c8c8c8'; for (let y = 0; y < 64; y += 8) { g.fillRect(0, y, 64, 1.5); for (let x = (y / 8) % 2 ? 8 : 0; x < 64; x += 16) g.fillRect(x, y, 1.5, 8) } },
  WoodPlanks: (g) => { g.fillStyle = '#cfcfcf'; for (let y = 0; y < 64; y += 8) g.fillRect(0, y, 64, 1.5) },
  RoofShingles: (g) => { g.fillStyle = '#b8b8b8'; for (let y = 0; y < 64; y += 8) { g.fillRect(0, y, 64, 2); for (let x = (y / 8) % 2 ? 6 : 0; x < 64; x += 12) g.fillRect(x, y, 1.5, 8) } },
  Fabric: (g) => { g.fillStyle = '#e0e0e0'; for (let x = 0; x < 64; x += 4) g.fillRect(x, 0, 1, 64) },
  Concrete: (g) => { for (let i = 0; i < 400; i++) { const v = 205 + ((i * 37) % 50); g.fillStyle = 'rgb(' + v + ',' + v + ',' + v + ')'; g.fillRect((i * 53) % 64, (i * 29) % 64, 2, 2) } },
}
PATTERN.Pebble = PATTERN.Concrete
// Corrugated steel's ribs (containers, sheds): a rib every 2 studs, across the face's width.
PATTERN.CorrugatedSteel = (g) => { for (let x = 0; x < 64; x += 16) { g.fillStyle = '#9a9a9a'; g.fillRect(x, 0, 4, 64); g.fillStyle = '#e8e8e8'; g.fillRect(x + 8, 0, 3, 64) } }
const patternTex = {}
function patterned(mat, material, size) {
  const draw = PATTERN[material]
  if (!draw) return mat
  patternTex[material] ??= (() => {
    const c = document.createElement('canvas'); c.width = c.height = 64
    const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, 64, 64); draw(g)
    const t = new T.CanvasTexture(c); t.wrapS = t.wrapT = T.RepeatWrapping; t.colorSpace = T.SRGBColorSpace
    return t
  })()
  // A block's faces in three.js order (+X, -X, +Y, -Y, +Z, -Z), each with its own width and height.
  const [x, y, z] = size
  return [[z, y], [z, y], [x, z], [x, z], [x, y], [x, y]].map(([w, h]) => {
    const m = mat.clone(); m.map = patternTex[material].clone(); m.map.repeat.set(w / 8, h / 8); m.map.needsUpdate = true
    return m
  })
}
// Every part as Roblox shapes it: blocks, cylinders along X, balls, meshes stretched to their part.
function addParts(scene, parts) {
for (const p of parts) {
  let geo = unit[p.shape] || unit.Block
  let scale = p.size
  if (p.mesh && S.meshes[p.mesh]) {
    const m = S.meshes[p.mesh]
    geo = geoCache[p.mesh] ??= (() => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(m.pos, 3)); g.setIndex(m.idx); if (m.nrm) g.setAttribute('normal', new T.Float32BufferAttribute(m.nrm, 3)); else g.computeVertexNormals(); return g })()
    scale = p.size.map((v, i) => (m.size[i] < 1e-4 ? 1 : v / m.size[i]))
  }
  const look = MAT[p.material] || {}
  // See-through neon glows in Roblox, adding its light to what's behind it.
  const mat = p.material === 'Neon' && p.transparency > 0
    ? new T.MeshBasicMaterial({ color: '#' + p.color, transparent: true, opacity: 1 - p.transparency, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false })
    : new T.MeshStandardMaterial({ color: '#' + p.color, transparent: p.transparency > 0, opacity: 1 - p.transparency, roughness: look.roughness ?? 0.6, metalness: look.metalness ?? 0, emissive: look.emissive ? '#' + p.color : '#000', emissiveIntensity: look.emissive ?? 0, flatShading: !!p.mesh && !S.meshes[p.mesh]?.nrm && !S.meshes[p.mesh]?.smooth })
  if (p.shape === 'Wedge' || p.shape === 'CornerWedge') mat.side = T.DoubleSide
  let mats = !p.mesh && (p.shape === 'Block' || !p.shape) ? patterned(mat, p.material, p.size) : mat
  if (p.texture && TEX[p.texture.image] && !p.mesh && (p.shape === 'Block' || !p.shape)) {
    const t = TEX[p.texture.image].clone()
    t.repeat.set(p.size[0] / p.texture.span[0], p.size[2] / p.texture.span[1])
    t.offset.set(p.texture.offset[0] / p.texture.span[0], p.texture.offset[1] / p.texture.span[1])
    const top = mat.clone(); top.map = t; top.color.set('#' + (p.texture.color || 'ffffff'))
    mats = [mat, mat, top, mat, mat, mat]
    // A see-through texture (snow lying over the lawn): the part's own colour shows through it.
    const tt = p.texture.transparency || 0
    if (tt > 0) {
      top.color.lerp(new T.Color('#' + p.color), tt)
      top.map = null
      const tinted = mat.clone(); tinted.map = t; tinted.color.set('#' + (p.texture.color || 'ffffff')); tinted.transparent = true; tinted.opacity = 1 - tt; tinted.polygonOffset = true; tinted.polygonOffsetFactor = -1
      const over = new T.Mesh(new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2).translate(0, 0.5, 0), tinted)
      over.userData.texturedTop = true
      mats.overlay = over
      top.color.set('#' + p.color)
    }
  }
  const mesh = new T.Mesh(geo, mats)
  const [x, y, z, a, b, c, d, e, f, g, h, i] = p.cf
  const m4 = new T.Matrix4().set(a, b, c, x, d, e, f, y, g, h, i, z, 0, 0, 0, 1)
  mesh.matrixAutoUpdate = false
  mesh.matrix.copy(m4)
  // A real MeshPart from an uploaded pack: Roblox's glTF import turned its geometry half round.
  if (p.imported) mesh.matrix.multiply(new T.Matrix4().makeRotationY(Math.PI))
  mesh.matrix.multiply(new T.Matrix4().makeScale(...scale))
  if (Array.isArray(mats) && mats.overlay) {
    const o = mats.overlay
    o.matrixAutoUpdate = false
    o.matrix.copy(mesh.matrix)
    scene.add(o)
  }
  mesh.castShadow = p.transparency < 0.5 && Math.max(...p.size) < 500
  mesh.receiveShadow = true
  // A fully see-through part only carries words on its SurfaceGui (drawn below).
  if (p.transparency < 1) scene.add(mesh)
  // Decals: the picture laid flat over the side of the part facing that way (on a rounded head,
  // projected straight on as Roblox does), tinted by its Color3.
  for (const dcl of p.decals || []) {
    const tex = DECAL[dcl.texture]
    const AX = { Front: [2, -1], Back: [2, 1], Right: [0, 1], Left: [0, -1], Top: [1, 1], Bottom: [1, -1] }[dcl.face]
    if (!tex || !AX) continue
    const src = geo.index ? geo.toNonIndexed() : geo
    const pos = src.getAttribute('position')
    const keep = [], uv = []
    for (let i = 0; i + 2 < pos.count; i += 3) {
      const tri = [0, 1, 2].map((k) => [pos.getX(i + k), pos.getY(i + k), pos.getZ(i + k)])
      const n = new T.Vector3(...tri[1].map((x, k) => x - tri[0][k])).cross(new T.Vector3(...tri[2].map((x, k) => x - tri[0][k]))).normalize()
      if ([n.x, n.y, n.z][AX[0]] * AX[1] < 0.15) continue
      for (const q of tri) {
        keep.push(...q)
        const [x, y, z] = q
        const map = { Front: [0.5 - x, 0.5 + y], Back: [0.5 + x, 0.5 + y], Right: [0.5 - z, 0.5 + y], Left: [0.5 + z, 0.5 + y], Top: [0.5 + x, 0.5 + z], Bottom: [0.5 + x, 0.5 - z] }[dcl.face]
        uv.push(...map)
      }
    }
    const g2 = new T.BufferGeometry()
    g2.setAttribute('position', new T.Float32BufferAttribute(keep, 3))
    g2.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    g2.computeVertexNormals()
    const dm = new T.MeshStandardMaterial({ map: tex, color: '#' + (dcl.color || 'ffffff'), transparent: true, opacity: 1 - (dcl.transparency || 0), roughness: 0.7, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, depthWrite: false })
    const dmesh = new T.Mesh(g2, dm)
    dmesh.matrixAutoUpdate = false
    dmesh.matrix.copy(mesh.matrix)
    scene.add(dmesh)
  }
  // Custom paint patterns: each face's tile laid flat over the triangles facing that way, as
  // Roblox's Texture projects onto a part's face.
  for (const t of [...(p.patterns || [])].sort((a, b) => (a.z ?? 1) - (b.z ?? 1))) {
    if (!TEX[t.image]) continue
    const TILE = { Front: [[-1, 0, 0], [0, -1, 0]], Back: [[1, 0, 0], [0, -1, 0]], Right: [[0, 0, -1], [0, -1, 0]], Left: [[0, 0, 1], [0, -1, 0]], Top: [[1, 0, 0], [0, 0, 1]], Bottom: [[-1, 0, 0], [0, 0, 1]] }
    const AXIS = { Top: [1, 1], Bottom: [1, -1], Right: [0, 1], Left: [0, -1], Back: [2, 1], Front: [2, -1] }[t.face]
    if (!AXIS) continue
    const src = geo.index ? geo.toNonIndexed() : geo
    const pos = src.getAttribute('position')
    const keep = [], uv = []
    const v = (i) => [pos.getX(i), pos.getY(i), pos.getZ(i)]
    for (let i = 0; i + 2 < pos.count; i += 3) {
      const [a, b, c] = [v(i), v(i + 1), v(i + 2)]
      const n = new T.Vector3(...b.map((x, k) => x - a[k])).cross(new T.Vector3(...c.map((x, k) => x - a[k])))
      const m = [Math.abs(n.x * scale[0] ** -1), Math.abs(n.y / scale[1]), Math.abs(n.z / scale[2])]
      const dom = m.indexOf(Math.max(...m))
      if (dom !== AXIS[0] || Math.sign([n.x, n.y, n.z][dom]) !== AXIS[1]) continue
      for (const q of [a, b, c]) {
        keep.push(...q)
        const s = q.map((x, k) => x * scale[k])
        // Along the tile's U (across) and V (down) as Roblox lays it on that face, less its offset.
        const [U, V] = TILE[t.face]
        const dot = (a) => a[0] * s[0] + a[1] * s[1] + a[2] * s[2]
        const off = t.offset ?? [0, 0]
        uv.push((dot(U) - off[0]) / t.span, -(dot(V) - off[1]) / (t.spanV ?? t.span))
      }
    }
    if (!keep.length) continue
    const og = new T.BufferGeometry()
    og.setAttribute('position', new T.Float32BufferAttribute(keep, 3))
    og.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    og.computeVertexNormals()
    const map = TEX[t.image].clone()
    map.needsUpdate = true
    const over = new T.Mesh(og, new T.MeshStandardMaterial({ map, color: '#' + (t.color ?? 'ffffff'), transparent: true, opacity: 1 - (t.transparency ?? 0), roughness: 0.6, polygonOffset: true, polygonOffsetFactor: -2 - (t.z ?? 1), polygonOffsetUnits: -2 - (t.z ?? 1) }))
    over.matrixAutoUpdate = false
    over.matrix.copy(mesh.matrix)
    scene.add(over)
  }
  if (p.picture && TEX[p.picture.image]) {
    // A picture of a SurfaceGui laid on one face (scene.textures[image]): boards whose labels the
    // flat gui renderer drew (a leaderboard's rows), so the 3D board isn't drawn blank.
    const map = TEX[p.picture.image].clone(); map.needsUpdate = true; map.wrapS = map.wrapT = T.ClampToEdgeWrapping
    const pic = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map, transparent: true }))
    pic.matrixAutoUpdate = false
    const turn = { Right: Math.PI / 2, Left: -Math.PI / 2, Front: Math.PI }[p.picture.face ?? 'Front'] ?? 0
    const across = turn === 0 || turn === Math.PI ? p.size[0] : p.size[2], depth = turn === 0 || turn === Math.PI ? p.size[2] : p.size[0]
    pic.matrix.copy(m4).multiply(new T.Matrix4().makeRotationY(turn)).multiply(new T.Matrix4().makeTranslation(0, 0, depth / 2 + 0.02)).multiply(new T.Matrix4().makeScale(across, p.size[1], 1))
    scene.add(pic)
  }
  if (p.text?.strip) {
    // Labels or plain frames side by side across the face, clear between them.
    const cv = document.createElement('canvas'); cv.width = Math.min(4096, 128 * Math.max(1, p.text.strip.length)); cv.height = Math.max(16, Math.min(512, Math.round(cv.width * p.size[1] / Math.max(p.text.face === 'Left' || p.text.face === 'Right' ? p.size[2] : p.size[0], 0.01))))
    const x2 = cv.getContext('2d')
    for (const c of p.text.strip) {
      x2.fillStyle = '#' + c.bg; 
      if (c.round) {
        const w = c.w * cv.width, h = c.h * cv.height
        x2.beginPath(); x2.roundRect(c.x * cv.width, c.y * cv.height, w, h, c.round * Math.min(w, h)); x2.fill()
      } else x2.fillRect(c.x * cv.width, (c.y ?? 0) * cv.height, c.w * cv.width + 1, (c.h || 1) * cv.height)
      if (c.text) {
        let fs = cv.height * 0.7; x2.font = '900 ' + fs + 'px Arial Black, sans-serif'; x2.textAlign = 'center'; x2.textBaseline = 'middle'
        while (x2.measureText(c.text).width > c.w * cv.width * 0.88 && fs > 6) { fs -= 1; x2.font = '900 ' + fs + 'px Arial Black, sans-serif' }
        x2.fillStyle = '#' + c.fg; x2.fillText(c.text, (c.x + c.w / 2) * cv.width, cv.height / 2 + 1)
      }
    }
    const tex = new T.CanvasTexture(cv); tex.colorSpace = T.SRGBColorSpace
    const face = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: tex, transparent: true }))
    face.matrixAutoUpdate = false
    // Roblox's faces: Back is +Z (the plane's own side), Right +X, Left -X, Front -Z; the label's
    // left to right runs as Roblox lays it out, seen from outside the face.
    const turn = { Right: Math.PI / 2, Left: -Math.PI / 2, Front: Math.PI }[p.text.face] ?? 0
    const across = turn === 0 || turn === Math.PI ? p.size[0] : p.size[2], depth = turn === 0 || turn === Math.PI ? p.size[2] : p.size[0]
    face.matrix.copy(m4).multiply(new T.Matrix4().makeRotationY(turn)).multiply(new T.Matrix4().makeTranslation(0, 0, depth / 2 + 0.02)).multiply(new T.Matrix4().makeScale(across, p.size[1], 1))
    scene.add(face)
  } else if (p.text) {
    const cv = document.createElement('canvas'); cv.width = 512; cv.height = Math.max(64, Math.round(512 * p.size[1] / Math.max(p.size[0], 0.01)))
    const x2 = cv.getContext('2d'); if (!p.text.clear) { x2.fillStyle = '#' + p.text.bg; x2.fillRect(0, 0, cv.width, cv.height) } x2.fillStyle = '#' + p.text.fg
    // Chequers (the finish line): two rows of squares, as Builder draws them.
    if (p.text.checker) for (let i = 0; i < p.text.checker; i++) for (let j = 0; j < 2; j++) if ((i + j) % 2) x2.fillRect(i * cv.width / p.text.checker, j * cv.height / 2, cv.width / p.text.checker + 1, cv.height / 2 + 1)
    const turn0 = { Right: Math.PI / 2, Left: -Math.PI / 2, Front: Math.PI }[p.text.face] ?? 0
    const across0 = turn0 === 0 || turn0 === Math.PI ? p.size[0] : p.size[2]
    if (across0 > 0.01) cv.height = Math.max(32, Math.min(2048, Math.round(512 * p.size[1] / across0)))
    x2.fillStyle = '#' + p.text.bg; if (!p.text.clear) x2.fillRect(0, 0, cv.width, cv.height); x2.fillStyle = '#' + p.text.fg
    if (p.text.checker) for (let i = 0; i < p.text.checker; i++) for (let j = 0; j < 2; j++) if ((i + j) % 2) x2.fillRect(i * cv.width / p.text.checker, j * cv.height / 2, cv.width / p.text.checker + 1, cv.height / 2 + 1)
    const fam = p.text.font && window.FONTS.includes(p.text.font) ? 'rbx-' + p.text.font : 'Arial Black, sans-serif'
    const lines = String(p.text.text).split('\\n')
    const pxs = cv.width / Math.max(across0, 0.01)
    const sw = p.text.ustroke ? p.text.ustroke[1] * pxs * 2 : 0
    // Roblox's TextScaled inside the label's padding (top 10%, bottom 6%, sides 3%).
    const boxW = cv.width * 0.94 - sw, boxH = cv.height * 0.84 - sw
    let fs = boxH / lines.length; x2.font = '900 ' + fs + 'px ' + fam; x2.textAlign = 'center'; x2.textBaseline = 'middle'
    while (Math.max(...lines.map((l) => x2.measureText(l).width)) > boxW && fs > 4) { fs *= 0.95; x2.font = '900 ' + fs + 'px ' + fam }
    const cy0 = cv.height * 0.1 + (cv.height * 0.84) / 2
    lines.forEach((l, i) => {
      const y = cy0 + (i - (lines.length - 1) / 2) * fs + fs * 0.06
      // A drop shadow (a Shadow label under the words): the letters again, offset, in its colour.
      if (p.text.shadow) {
        const d = p.text.shadow[1] * cv.height
        x2.fillStyle = x2.strokeStyle = '#' + p.text.shadow[0]
        if (sw) { x2.lineJoin = 'round'; x2.lineWidth = sw; x2.strokeText(l, cv.width / 2 + d, y + d) }
        x2.fillText(l, cv.width / 2 + d, y + d)
      }
      if (p.text.ustroke) { x2.lineJoin = 'round'; x2.lineWidth = sw; x2.strokeStyle = '#' + p.text.ustroke[0]; x2.strokeText(l, cv.width / 2, y) }
      else if (p.text.stroke) { x2.lineJoin = 'round'; x2.lineWidth = fs * 0.18; x2.strokeStyle = '#' + p.text.stroke; x2.strokeText(l, cv.width / 2, y) }
      if (!p.text.checker) {
        if (p.text.grad) { const g = x2.createLinearGradient(0, y - fs / 2, 0, y + fs / 2); g.addColorStop(0, '#' + p.text.grad[0]); g.addColorStop(1, '#' + p.text.grad[1]); x2.fillStyle = g }
        else x2.fillStyle = '#' + p.text.fg
        x2.fillText(l, cv.width / 2, y)
      }
    })
    const tex = new T.CanvasTexture(cv); tex.colorSpace = T.SRGBColorSpace
    const face = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: tex, transparent: !!p.text.clear }))
    face.matrixAutoUpdate = false
    // On the face its SurfaceGui is on (Back, +Z, when not said: older scenes).
    const turn = { Right: Math.PI / 2, Left: -Math.PI / 2, Front: Math.PI }[p.text.face] ?? 0
    const across = turn === 0 || turn === Math.PI ? p.size[0] : p.size[2], depth = turn === 0 || turn === Math.PI ? p.size[2] : p.size[0]
    face.matrix.copy(m4).multiply(new T.Matrix4().makeRotationY(turn)).multiply(new T.Matrix4().makeTranslation(0, 0, depth / 2 + 0.02)).multiply(new T.Matrix4().makeScale(across, p.size[1], 1))
    scene.add(face)
  }
}
}
addParts(scene, S.parts)
// Things that move from frame to frame (scene.actors: lists of parts about their own middle), stood
// where the frame says by window.FRAME below.
const actors = (S.actors || []).map((parts) => {
  const g = new T.Group()
  g.matrixAutoUpdate = false
  addParts(g, parts)
  scene.add(g)
  return g
})
// A room (the Daily Spin's tyre shop): no sun or sky light, only its ambient and its own lamps.
if (S.room) {
  scene.background = new T.Color('#' + (S.fog?.color ?? '120c1c'))
  hemi.color.set('#' + S.room.ambient); hemi.groundColor.set('#' + S.room.ambient); hemi.intensity = S.room.strength ?? 1.2
  sun.visible = false
}
for (const l of Array.isArray(S.lights) ? S.lights : []) {
  const color = '#' + l.color
  const light = l.kind === 'SpotLight'
    ? new T.SpotLight(color, l.brightness * 260, l.range * 1.6, (l.angle / 2) * Math.PI / 180, 0.5, 1.2)
    : new T.PointLight(color, l.brightness * 180, l.range * 1.6, 1.2)
  light.position.set(...l.at)
  if (l.kind === 'SpotLight') { light.target.position.set(l.at[0] + l.dir[0] * 50, l.at[1] + l.dir[1] * 50, l.at[2] + l.dir[2] * 50); scene.add(light.target) }
  scene.add(light)
}
// A near plane well out from the camera: the software renderer's depth buffer is coarse, and road
// paint a tenth of a stud above the asphalt sank into it.
const cam = new T.PerspectiveCamera(S.camera?.fov ?? 40, W / H, S.camera?.near ?? 8, S.camera?.far ?? (S.sky?.Up ? 40000 : 6000))
const c = S.camera ?? { at: [0, 0, 0], from: [260, 300, 330] }
cam.position.set(...c.from); cam.lookAt(new T.Vector3(...c.at))
// Beams: a strip from one end to the other, turned to face the camera, fading along its length.
for (const b of S.beams || []) {
  const p0 = new T.Vector3(...b.from), p1 = new T.Vector3(...b.to)
  const mid = p0.clone().add(p1).multiplyScalar(0.5)
  const side = p1.clone().sub(p0).cross(cam.position.clone().sub(mid)).normalize()
  // (soft: drawn with a picture that fades out to both sides, so it's strips across, bright in the middle.)
  const n = b.soft ? 16 : 1
  const pos = [], rgba = [], index = []
  const col = new T.Color('#' + b.color)
  for (let i = 0; i <= n; i++) {
    const x = i / n - 0.5
    const k = b.soft ? Math.max(0, Math.exp(-x * x * 18) - Math.exp(-4.5)) : 1
    // (keys: how see-through it is at points along it, when it's more than its two ends.)
    const keys = b.keys || [[0, b.fade[0]], [1, b.fade[1]]], m = keys.length
    for (const [t, clear] of keys) {
      const q = p0.clone().lerp(p1, t).addScaledVector(side, x * (b.width[0] + (b.width[1] - b.width[0]) * t))
      pos.push(q.x, q.y, q.z)
      rgba.push(col.r, col.g, col.b, (1 - clear) * k)
    }
    if (i < n) for (let j = 0; j < m - 1; j++) {
      const a = m * i + j, c = a + m
      index.push(a, c, a + 1, c, c + 1, a + 1)
    }
  }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(rgba, 4))
  g.setIndex(index)
  scene.add(new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, transparent: true, side: T.DoubleSide, depthWrite: false, blending: b.glow > 0.5 ? T.AdditiveBlending : T.NormalBlending, toneMapped: false })))
}
// Haze starts past what the camera looks at, as the game's light Atmosphere does.
const reach = cam.position.distanceTo(new T.Vector3(...c.at))
scene.fog = S.fog ? new T.Fog('#' + S.fog.color, S.fog.start, S.fog.end) : new T.Fog('#bcd9f2', reach * 1.1, reach + 3000)
// The sky: each face is a picture of what a camera looking that way saw (tools/sky/build.mjs),
// so each hangs square in front of the camera that way, a skybox round where it stands. Hung the
// way Roblox hangs them: Left, Back, Right, Front an upright strip, Up's top edge on Left and
// Down's top edge on Right (a cubemap's py turned clockwise, ny anticlockwise).
if (S.sky?.Up) {
  const FACES = { Lf: [[1, 0, 0], [0, 1, 0]], Bk: [[0, 0, 1], [0, 1, 0]], Rt: [[-1, 0, 0], [0, 1, 0]], Ft: [[0, 0, -1], [0, 1, 0]], Up: [[0, 1, 0], [1, 0, 0]], Dn: [[0, -1, 0], [-1, 0, 0]] }
  const D = 20000
  for (const [face, [look, up]] of Object.entries(FACES)) {
    const t = await new T.TextureLoader().loadAsync(S.sky[face])
    t.colorSpace = T.SRGBColorSpace
    const L = new T.Vector3(...look), U = new T.Vector3(...up), R = new T.Vector3().crossVectors(L, U)
    const q = new T.Mesh(new T.PlaneGeometry(2 * D, 2 * D), new T.MeshBasicMaterial({ map: t, fog: false, toneMapped: false, depthWrite: false }))
    q.matrixAutoUpdate = false
    q.matrix.makeBasis(R, U, L.clone().negate()).setPosition(L.clone().multiplyScalar(D).add(cam.position))
    q.renderOrder = -1
    scene.add(q)
  }
}
// Weather shots (tools/emulate/weatherShot.luau): the light the game set, relative to DayNight's
// noon (lightingBase), and the particles and beams it set up, scattered as Roblox would have them.
if (S.lighting && S.lightingBase) {
  const L = S.lighting, B = S.lightingBase
  const col = (h) => new T.Color('#' + h)
  const lum = (c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
  const sunNow = col(L.sun), sunBase = col(B.sun)
  sun.intensity *= L.brightness / Math.max(B.brightness, 0.01)
  sun.color.multiply(new T.Color(sunNow.r / Math.max(sunBase.r, 0.01), sunNow.g / Math.max(sunBase.g, 0.01), sunNow.b / Math.max(sunBase.b, 0.01)))
  const amb = col(L.ambient), ambBase = col(B.ambient)
  for (const o of scene.children) if (o.isHemisphereLight) {
    o.intensity *= Math.min(3, lum(amb) / Math.max(lum(ambBase), 0.01))
    o.color.lerp(amb, 0.5)
  }
  renderer.toneMappingExposure = 2 ** (L.exposure - B.exposure)
  renderer.domElement.style.filter = 'saturate(' + (1 + L.saturation - B.saturation).toFixed(3) + ') contrast(' + (1 + L.contrast - B.contrast).toFixed(3) + ')'
  if (L.air) {
    const k = L.air.density
    const near = reach * (1.1 - Math.min(1, Math.max(0, (k - 0.08) * 2.4)))
    scene.fog = new T.Fog('#' + L.air.color, near, near + Math.max(200, 3000 * (0.08 / k)))
    scene.background = new T.Color('#8ec5f0').lerp(col(L.air.color), Math.min(1, (k - 0.08) * 3)).multiplyScalar(Math.min(1, lum(amb) / Math.max(lum(ambBase), 0.01)))
  }
}
if (S.effects) {
  const interp = (list, f) => { const n = list.length - 1; const x = Math.min(n, Math.max(0, f * n)); const i = Math.floor(x); return i >= n ? list[n] : list[i] + (list[i + 1] - list[i]) * (x - i) }
  const disc = (ring) => { const cv = document.createElement('canvas'); cv.width = cv.height = 64; const g = cv.getContext('2d'); const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); if (ring) { gr.addColorStop(0.55, 'rgba(255,255,255,0)'); gr.addColorStop(0.75, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)') } else { gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(1, 'rgba(255,255,255,0)') } g.fillStyle = gr; g.fillRect(0, 0, 64, 64); return new T.CanvasTexture(cv) }
  const view = new T.Vector3().subVectors(cam.position, new T.Vector3(...c.at)).normalize()
  for (const e of Array.isArray(S.effects.emitters) ? S.effects.emitters : []) {
    const [x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22] = e.cf
    const X = new T.Vector3(r00, r10, r20), Y = new T.Vector3(r01, r11, r21), Z = new T.Vector3(r02, r12, r22), P = new T.Vector3(x, y, z)
    const dir = e.dir === 'Top' ? Y.clone() : Y.clone().negate()
    const life = (e.life[0] + e.life[1]) / 2, speed = (e.speed[0] + e.speed[1]) / 2
    const count = Math.min(6000, Math.round(e.rate * life))
    const color = new T.Color('#' + e.color)
    if (e.orientation === 'VelocityParallel') {
      const pos = [], cols = []
      for (let i = 0; i < count; i++) {
        const a = Math.random() * life, f = a / life
        const p = P.clone().addScaledVector(X, (Math.random() - 0.5) * e.size[0]).addScaledVector(Z, (Math.random() - 0.5) * e.size[2]).addScaledVector(dir, speed * a)
        const len = interp(e.psize, f) * (1 + e.squash)
        const q = p.clone().addScaledVector(dir, -len)
        const op = 1 - interp(e.transparency, f)
        pos.push(p.x, p.y, p.z, q.x, q.y, q.z)
        cols.push(color.r * op, color.g * op, color.b * op, color.r * op, color.g * op, color.b * op)
      }
      const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new T.Float32BufferAttribute(cols, 3))
      scene.add(new T.LineSegments(g, new T.LineBasicMaterial({ vertexColors: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, fog: false })))
    } else {
      const ring = e.orientation === 'VelocityPerpendicular'
      const tex = disc(ring)
      for (const f of [0.15, 0.5, 0.85]) {
        const pos = []
        for (let i = 0; i < count / 3; i++) {
          const a = (f + (Math.random() - 0.5) * 0.3) * life
          const p = P.clone().addScaledVector(X, (Math.random() - 0.5) * e.size[0]).addScaledVector(Z, (Math.random() - 0.5) * e.size[2]).addScaledVector(dir, speed * a)
          pos.push(p.x, p.y, p.z)
        }
        const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
        scene.add(new T.Points(g, new T.PointsMaterial({ map: tex, color, size: interp(e.psize, f) * (ring ? 1 : 1.2), sizeAttenuation: true, transparent: true, opacity: 1 - interp(e.transparency, f), depthWrite: false, fog: false })))
      }
    }
  }
  for (const b of Array.isArray(S.effects.beams) ? S.effects.beams : []) {
    const pts = b.points.map((p) => new T.Vector3(...p))
    const pos = [], cols = [], idx = []
    const color = new T.Color('#' + b.color)
    pts.forEach((p, i) => {
      const a = pts[Math.max(0, i - 1)], d = pts[Math.min(pts.length - 1, i + 1)]
      const side = new T.Vector3().subVectors(d, a).cross(view).normalize()
      const w = (b.width[0] + (b.width[1] - b.width[0]) * (i / Math.max(1, pts.length - 1))) / 2
      const op = 1 - b.transparency[Math.min(i, b.transparency.length - 1)]
      for (const s of [-1, 1]) { const v = p.clone().addScaledVector(side, s * w); pos.push(v.x, v.y, v.z); cols.push(color.r * op, color.g * op, color.b * op) }
      if (i > 0) { const k = i * 2; idx.push(k - 2, k - 1, k, k - 1, k + 1, k) }
    })
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new T.Float32BufferAttribute(cols, 3)); g.setIndex(idx)
    const m = new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, depthTest: !b.name.startsWith('Bow'), side: T.DoubleSide, fog: false, toneMapped: false }))
    m.renderOrder = 7
    scene.add(m)
  }
}
// Night shots (tools/emulate/fireworks.luau): a dark sky, low light, neon still glowing.
if (S.night) {
  scene.background = new T.Color('#' + (S.night.sky ?? '0a1230'))
  scene.fog = new T.Fog('#' + (S.night.sky ?? '0a1230'), 900, 4000)
  sun.intensity *= S.night.sun ?? 0.12
  for (const o of scene.children) if (o.isHemisphereLight) { o.intensity *= S.night.ambient ?? 0.3; o.color.set('#8aa0ff') }
}
// Sparks (fireworks.luau simulates the particles): [x, y, z, hex colour, size, opacity] each,
// drawn as soft additive glows.
if (Array.isArray(S.sparks) && S.sparks.length) {
  const cv = document.createElement('canvas'); cv.width = cv.height = 64
  const g2 = cv.getContext('2d'); const gr = g2.createRadialGradient(32, 32, 0, 32, 32, 32)
  gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.25, 'rgba(255,255,255,0.85)'); gr.addColorStop(1, 'rgba(255,255,255,0)')
  g2.fillStyle = gr; g2.fillRect(0, 0, 64, 64)
  const tex = new T.CanvasTexture(cv)
  const bySize = new Map()
  for (const sp of S.sparks) {
    const key = Math.round(sp[4] * 2) / 2
    if (!bySize.has(key)) bySize.set(key, [])
    bySize.get(key).push(sp)
  }
  for (const [size, list] of bySize) {
    const pos = [], cols = []
    for (const sp of list) {
      const col = new T.Color('#' + sp[3]); const op = sp[5]
      pos.push(sp[0], sp[1], sp[2]); cols.push(col.r * op, col.g * op, col.b * op)
    }
    const geo = new T.BufferGeometry(); geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); geo.setAttribute('color', new T.Float32BufferAttribute(cols, 3))
    scene.add(new T.Points(geo, new T.PointsMaterial({ map: tex, vertexColors: true, size: size * 1.6, sizeAttenuation: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, fog: false, toneMapped: false })))
  }
}
if (Array.isArray(S.streaks) && S.streaks.length) {
  // Streaks as thin additive quads facing the camera, as wide as the spark.
  const pos = [], cols = []
  for (const st of S.streaks) {
    const a = new T.Vector3(st[0], st[1], st[2]), b = new T.Vector3(st[3], st[4], st[5])
    const col = new T.Color('#' + st[6]); const op = st[7]; const w = st[8] * 0.45
    const mid = a.clone().add(b).multiplyScalar(0.5)
    const toCam = new T.Vector3().subVectors(cam.position, mid).normalize()
    const along = new T.Vector3().subVectors(b, a)
    if (along.lengthSq() < 1e-6) along.set(0, 1, 0)
    const side = along.clone().cross(toCam).normalize().multiplyScalar(w)
    const q = [a.clone().add(side), a.clone().sub(side), b.clone().add(side), b.clone().sub(side)]
    for (const i of [0, 1, 2, 1, 3, 2]) { pos.push(q[i].x, q[i].y, q[i].z); cols.push(col.r * op, col.g * op, col.b * op) }
  }
  const geo = new T.BufferGeometry(); geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); geo.setAttribute('color', new T.Float32BufferAttribute(cols, 3))
  scene.add(new T.Mesh(geo, new T.MeshBasicMaterial({ vertexColors: true, transparent: true, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide, fog: false, toneMapped: false })))
}
renderer.render(scene, cam)

// Screens: ScreenGui frames as absolutely placed boxes, drawn as Roblox would: children over
// parents, siblings by ZIndex, UIStroke outlines outside the box (text strokes around the
// letters), UIGradient colour stops and rotation, and Roblox's Fredoka One and Nunito fonts.
const fonts = document.createElement('link')
fonts.rel = 'stylesheet'
fonts.href = 'https://fonts.googleapis.com/css2?family=Fredoka+One&family=Figtree:wght@400;700;800;900&family=Nunito:wght@400;700;800;900&family=Bangers&family=Luckiest+Guy&family=Michroma&family=Oswald:wght@400;700&family=Sarpanch:wght@400;900&display=block'
document.head.append(fonts)
const ui = document.getElementById('ui')
// Builder Sans (Roblox's own face) isn't on Google Fonts: Figtree is the closest stand-in here.
const FAMILY = { BuilderSans: (window.BUILDER && window.BUILDER.length ? "'Builder Sans'," : '') + 'Figtree,system-ui,sans-serif', FredokaOne: "'Fredoka One','Arial Rounded MT Bold',system-ui,sans-serif", Nunito: "Nunito,system-ui,sans-serif", Bangers: 'Bangers,sans-serif', LuckiestGuy: "'Luckiest Guy',sans-serif", Michroma: 'Michroma,sans-serif', Oswald: 'Oswald,sans-serif', Sarpanch: 'Sarpanch,sans-serif' }
// (Any other of Roblox's faces the FONTS folder has: PermanentMarker, Merriweather...)
for (const f of window.FONTS) FAMILY[f] ??= 'rbx-' + f + ',sans-serif'
const rgba = (h, t = 0) => { const n = parseInt(h, 16); return 'rgba(' + (n >> 16 & 255) + ',' + (n >> 8 & 255) + ',' + (n & 255) + ',' + (1 - t).toFixed(3) + ')' }
function fill(node) {
  if (node.bg == null || node.bgT >= 1) return null
  if (!node.grad) return rgba(node.bg, node.bgT)
  const g = node.grad, n = g.stops.length
  // Roblox tints a UIGradient's colours by the frame's own BackgroundColor3 (white leaves them).
  const mul = (c) => { const a = parseInt(c, 16), b = parseInt(node.bg, 16); return [16, 8, 0].map((k) => Math.round(((a >> k) & 255) * ((b >> k) & 255) / 255).toString(16).padStart(2, '0')).join('') }
  if (g.ts) {
    // See-through by its own stops: every colour stop and every see-through stop, both read there.
    const read = (list, t, mixed) => { let k = 0; while (k < list.length - 2 && t > list[k + 1][0]) k++; const [a, x] = list[k], [b, y] = list[k + 1]; return mixed(x, y, Math.min(1, Math.max(0, (t - a) / Math.max(1e-6, b - a)))) }
    const num = (x, y, f) => x + (y - x) * f
    const hex = (x, y, f) => [16, 8, 0].map((s) => Math.round(num((parseInt(x, 16) >> s) & 255, (parseInt(y, 16) >> s) & 255, f)).toString(16).padStart(2, '0')).join('')
    const at = [...new Set([...g.stops, ...g.ts].map(([t]) => t))].sort((x, y) => x - y)
    return 'linear-gradient(' + (g.rot + 90) + 'deg,' + at.map((t) => rgba(mul(read(g.stops, t, hex)), 1 - (1 - node.bgT) * (1 - read(g.ts, t, num))) + ' ' + ((t + g.slide) * 100).toFixed(1) + '%').join(',') + ')'
  }
  const stops = g.stops.map(([t, c], i) => rgba(mul(c), 1 - (1 - node.bgT) * (1 - (g.t0 + (g.t1 - g.t0) * t))) + ' ' + (t * 100).toFixed(1) + '%')
  return 'linear-gradient(' + (g.rot + 90) + 'deg,' + stops.join(',') + ')'
}
// A ViewportFrame's picture: its own little scene, drawn from its camera with the frame's lighting.
let vr = null
function picture(v, w, h) {
  vr ??= new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true })
  vr.outputColorSpace = T.SRGBColorSpace
  vr.toneMapping = T.ACESFilmicToneMapping
  vr.setPixelRatio(2)
  vr.setSize(w, h)
  const sc = new T.Scene()
  if (v.scene) {
    // A scene on its own backdrop (not a shop card's picture), lit as Roblox lights a ViewportFrame:
    // the Ambient everywhere, plus LightColor from LightDirection.
    sc.add(new T.AmbientLight('#' + v.ambient, 2.2))
    const light = new T.DirectionalLight('#' + v.light, 2.2)
    light.position.set(-v.lightDir[0], -v.lightDir[1], -v.lightDir[2])
    sc.add(light)
  } else {
    sc.add(new T.HemisphereLight(0xffffff, '#' + (v.ambient || 'aaafb9'), 1.6))
    const light = new T.DirectionalLight(0xffffff, 2)
    light.position.set(1, 2, 1.2)
    sc.add(light)
  }
  addParts(sc, v.parts)
  const [x, y, z, a, b, c, d, e, f, g, hh, i] = v.cam.cf
  const cam = new T.PerspectiveCamera(v.cam.fov, w / h, 0.1, 5000)
  new T.Matrix4().set(a, b, c, x, d, e, f, y, g, hh, i, z, 0, 0, 0, 1).decompose(cam.position, cam.quaternion, cam.scale)
  vr.render(sc, cam)
  return vr.domElement.toDataURL()
}

function draw(node, into = ui, ox = 0, oy = 0) {
  if (node.visible === false) return
  const el = document.createElement('div')
  const [px, py, pw, ph] = node.abs
  Object.assign(el.style, { left: px - ox + 'px', top: py - oy + 'px', width: pw + 'px', height: ph + 'px' })
  const bg = fill(node)
  if (bg) el.style.background = bg
  // TEXT_AUDIT: anything drawn (a fill, an outline, a picture) is a box text must keep inside.
  if ((bg && (node.bgT ?? 0) < 0.6) || (node.stroke && node.stroke[2] < 0.6) || node.image) el.dataset.box = '1'
  if (node.corner != null) el.style.borderRadius = Math.min(node.corner, pw / 2, ph / 2) + 'px'
  // UIStroke borders sit outside the box, so a shadow ring rather than a CSS border.
  // (One cut by its own see-through UIGradient is a bordered box of its own, masked by that gradient.)
  if (node.stroke?.[3] && node.stroke[2] < 1) {
    const [w, color, t, g] = node.stroke
    const ring = document.createElement('div')
    const mask = 'linear-gradient(' + (g.rot + 90) + 'deg,' + g.ts.map(([at, v]) => 'rgba(0,0,0,' + (1 - v) + ') ' + (at * 100).toFixed(3) + '%').join(',') + ')'
    Object.assign(ring.style, { position: 'absolute', boxSizing: 'border-box', left: -w + 'px', top: -w + 'px', width: pw + 2 * w + 'px', height: ph + 2 * w + 'px', border: w + 'px solid ' + rgba(color, t), borderRadius: (node.corner != null ? Math.min(node.corner, pw / 2, ph / 2) + w : 0) + 'px', maskImage: mask, webkitMaskImage: mask })
    el.append(ring)
  } else if (node.stroke && node.stroke[2] < 1) el.style.boxShadow = '0 0 0 ' + node.stroke[0] + 'px ' + rgba(node.stroke[1], node.stroke[2])
  if (node.rot) el.style.transform = 'rotate(' + node.rot + 'deg)'
  if (node.text) {
    const t = document.createElement('span')
    t.textContent = node.text
    t.dataset.label = node.text
    t.dataset.stroke = node.textStroke && node.textStroke[2] < 1 ? node.textStroke[0] : 0
    Object.assign(t.style, { color: rgba(node.textColor, node.textT || 0), fontSize: node.textSize + 'px', fontFamily: FAMILY[node.font] || FAMILY.FredokaOne, fontWeight: node.font === 'Nunito' || node.font === 'BuilderSans' || node.font === 'Oswald' || node.font === 'Sarpanch' ? node.weight : 400, lineHeight: '1.15', textAlign: node.xAlign === 'Left' ? 'left' : node.xAlign === 'Right' ? 'right' : 'center', whiteSpace: node.wrapped ? 'normal' : 'pre', position: 'static', width: node.wrapped ? '100%' : 'auto' })
    el.style.justifyContent = node.xAlign === 'Left' ? 'flex-start' : node.xAlign === 'Right' ? 'flex-end' : 'center'
    el.style.alignItems = node.yAlign === 'Top' ? 'flex-start' : node.yAlign === 'Bottom' ? 'flex-end' : 'center'
    // Roblox's text stroke is an outline of that thickness around each letter.
    if (node.textStroke && node.textStroke[2] < 1) Object.assign(t.style, { webkitTextStroke: node.textStroke[0] * 2 + 'px ' + rgba(node.textStroke[1], node.textStroke[2]), paintOrder: 'stroke fill' })
    // A UIPadding shifts centred letters by half the difference of its sides, and moves letters
    // laid from a side in by all of that side.
    if (node.textPad) {
      const [l, r, tp, b] = node.textPad
      if (l || r || tp || b) Object.assign(t.style, { position: 'relative', left: (node.xAlign === 'Left' ? l : node.xAlign === 'Right' ? -r : (l - r) / 2) + 'px', top: (tp - b) / 2 + 'px' })
    }
    // Letters with a UIGradient: its colours over them, inside their outline.
    if (node.grad && new Set(node.grad.stops.map(([, c]) => c)).size > 1 && !node.scaled) {
      // (A pseudo-element, so the text audits read the words once.)
      if (!document.getElementById('glow-css')) {
        const css = document.createElement('style')
        css.id = 'glow-css'
        css.textContent = '.glow::after{content:attr(data-label);position:absolute;left:0;top:0;color:transparent;-webkit-text-stroke:0;background:var(--glow);-webkit-background-clip:text;background-clip:text}'
        document.head.append(css)
      }
      if (t.style.position === 'static') t.style.position = 'relative'
      t.classList.add('glow')
      t.style.setProperty('--glow', 'linear-gradient(' + (node.grad.rot + 90) + 'deg,' + node.grad.stops.map(([at, c]) => '#' + c + ' ' + at * 100 + '%').join(',') + ')')
    }
    el.append(t)
    // TextScaled: sized after the fonts load (below), as Roblox picks it.
    if (node.scaled) t.dataset.scaled = JSON.stringify([Math.min(100, node.textMax ?? 100), node.textMin ?? 1])
  }
  if (node.film) {
    const img = document.createElement('img')
    img.dataset.film = node.film
    Object.assign(img.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', visibility: 'hidden' })
    el.append(img)
  }
  if (node.viewport && node.viewport.cam && node.viewport.parts.length && pw > 4 && ph > 4) {
    const img = document.createElement('img')
    const src = picture(node.viewport, pw, ph)
    img.src = src
    Object.assign(img.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%' })
    // ImageColor3 multiplies the picture, ImageTransparency fades it (a car drawn as its shape).
    const tint = node.viewport.tint
    const wrap = document.createElement('div')
    Object.assign(wrap.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', opacity: 1 - (node.viewport.t || 0), isolation: 'isolate' })
    wrap.append(img)
    if (tint && tint.toUpperCase() !== 'FFFFFF') {
      const over = document.createElement('div')
      Object.assign(over.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', background: '#' + tint, mixBlendMode: 'multiply', maskImage: 'url(' + src + ')', maskSize: '100% 100%', webkitMaskImage: 'url(' + src + ')', webkitMaskSize: '100% 100%' })
      wrap.append(over)
    }
    el.append(wrap)
  }
  if (node.image && S.images?.[node.image.key] && node.image.t < 1) {
    // An ImageLabel: fitted like Roblox's ScaleType, tinted (ImageColor3 multiplies) when not white.
    const src = S.images[node.image.key]
    const fit = { Crop: 'cover', Fit: 'contain' }[node.image.scale] || 'fill'
    const wrap = document.createElement('div')
    Object.assign(wrap.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', opacity: 1 - node.image.t, isolation: 'isolate' })
    const r = node.image.rect
    // 9-sliced: the corners keep their size (SliceScale, in screen pixels), the sides and middle
    // stretch. Drawn as the picture's mask over the tint (the sliced pictures are white).
    const sl = node.image.slice
    if (sl) {
      const [iw, ih] = S.imageSize?.[node.image.key] ?? [256, 256]
      const k = sl[4]
      const cut = [sl[1], iw - sl[2], ih - sl[3], sl[0]].join(' ') + ' fill / ' + [sl[1] * k, (iw - sl[2]) * k, (ih - sl[3]) * k, sl[0] * k].map((v) => v + 'px').join(' ')
      const m = document.createElement('div')
      Object.assign(m.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', opacity: 1 - node.image.t, background: '#' + (node.image.color || 'ffffff'), WebkitMaskBoxImage: 'url(' + src + ') ' + cut })
      el.append(m)
      into.append(el)
      const kids = (Array.isArray(node.children) ? node.children : []).map((k, i) => [k, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])
      for (const [kid] of kids) draw(kid, el, px, py)
      return
    }
    // A sheet's piece: the sheet drawn scaled so the piece fills the box.
    const piece = r && { backgroundImage: 'url(' + src + ')', backgroundSize: ((S.imageSize?.[node.image.key]?.[0] ?? 1024) * pw / r[2]) + 'px ' + ((S.imageSize?.[node.image.key]?.[1] ?? 1024) * ph / r[3]) + 'px', backgroundPosition: (-r[0] * pw / r[2]) + 'px ' + (-r[1] * ph / r[3]) + 'px', backgroundRepeat: 'no-repeat' }
    const img = document.createElement(r ? 'div' : 'img')
    if (!r) img.src = src
    Object.assign(img.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', objectFit: fit }, piece || {})
    wrap.append(img)
    if (node.image.color && node.image.color.toLowerCase() !== 'ffffff') {
      const tint = document.createElement('div')
      const mask = r
        ? { WebkitMaskImage: piece.backgroundImage, maskImage: piece.backgroundImage, WebkitMaskSize: piece.backgroundSize, maskSize: piece.backgroundSize, WebkitMaskPosition: piece.backgroundPosition, maskPosition: piece.backgroundPosition, WebkitMaskRepeat: 'no-repeat', maskRepeat: 'no-repeat' }
        : { WebkitMaskImage: 'url(' + src + ')', maskImage: 'url(' + src + ')', WebkitMaskSize: '100% 100%', maskSize: '100% 100%' }
      Object.assign(tint.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', background: '#' + node.image.color, mixBlendMode: 'multiply' }, mask)
      wrap.append(tint)
    }
    el.append(wrap)
  }
  if (node.image && node.corner != null) el.style.overflow = 'hidden'
  into.append(el)
  // Children nest inside so a clipping frame (a scrolling list) hides what runs past it. Roblox's
  // ClipsDescendants cuts along the square box, never the UICorner's rounding, so the children sit
  // in a square clip of their own (a picture's corners poke out of a rounded tile as in the game).
  let holder = el
  if (node.clip) {
    holder = document.createElement('div')
    Object.assign(holder.style, { position: 'absolute', left: 0, top: 0, width: '100%', height: '100%', overflow: 'hidden' })
    el.append(holder)
  }
  const kids = (Array.isArray(node.children) ? node.children : []).map((k, i) => [k, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])
  for (const [k] of kids) draw(k, holder, px, py)
}
if (S.gui) {
  const nodes = [].concat(S.gui.nodes || S.gui)
  const boards = nodes.filter((n) => n.billboard)
  // Older dumps only had the bubble text; newer ones lay out each BillboardGui like a screen.
  if (!boards.length) for (const b of Array.isArray(S.gui.bubbles) ? S.gui.bubbles : []) {
    const v = new T.Vector3(...b.at).project(cam)
    if (v.z > 1) continue
    const x = (v.x + 1) / 2 * W - b.size[0] / 2, y = (1 - v.y) / 2 * H - b.size[1] / 2
    draw({ abs: [x, y, b.size[0], b.size[1]], bg: 'ffffff', bgT: 0, corner: 14, stroke: [3, '14213d', 0], text: b.text, textColor: '1b2a4a', textSize: 18 })
  }
  for (const b of boards) {
    const v = new T.Vector3(...b.at).project(cam)
    if (v.z > 1) continue
    const dx = (v.x + 1) / 2 * W - b.abs[2] / 2, dy = (1 - v.y) / 2 * H - b.abs[3] / 2
    const move = (n) => { if (n.abs) n.abs = [n.abs[0] + dx, n.abs[1] + dy, n.abs[2], n.abs[3]]; for (const c of Array.isArray(n.children) ? n.children : []) move(c) }
    move(b)
    draw(b)
  }
  // A screen's top-level frames stack by ZIndex too (GetChildren order isn't creation order in Lune).
  for (const [n] of nodes.map((n, i) => [n, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])) if (!n.billboard) draw(n)
}
// TOPBAR=1: Roblox's own menu and chat buttons over the top bar's left end (12 px in, 44 px
// round buttons on a dark pill), so a preview shows what they cover.
if (S.topbar) {
  const ui = document.getElementById('ui')
  const pill = document.createElement('div')
  Object.assign(pill.style, { left: '12px', top: '7px', width: '88px', height: '44px', borderRadius: '22px', background: 'rgba(18,18,21,0.72)', zIndex: 99999, justifyContent: 'space-around', color: '#fff', fontFamily: 'system-ui', fontSize: '20px' })
  pill.innerHTML = '<span>&#9776;</span><span>&#128172;</span>'
  ui.append(pill)
}
await document.fonts.ready
// TextScaled labels: the biggest whole size (up to 100 or their UITextSizeConstraint) whose lines
// fit the label's box, as Roblox draws them (the emulator leaves them at their TextSize).
for (const t of document.querySelectorAll('span[data-scaled]')) {
  const [max, min] = JSON.parse(t.dataset.scaled)
  const box = t.parentElement.getBoundingClientRect()
  for (let s = Math.floor(max); s >= Math.max(1, Math.ceil(min)); s--) {
    t.style.fontSize = s + 'px'
    const r = t.getBoundingClientRect()
    if ((r.width <= box.width + 0.5 && r.height <= box.height + 0.5) || s <= min) break
  }
}
await new Promise((r) => setTimeout(r, 300))
// An emoji on its own stands where Roblox draws it: its picture's middle this many pixels above its
// box's, by its size on the screen (measured in Studio; the same numbers as client/Ui.HIGH). Chrome's
// own offset differs, so a centred icon looked off in a preview and a wrong one could look right.
const HIGH = [[12, 0], [13, 0.4], [15, 1], [18, 1.6], [24, 1.8], [32, 3.5]]
const high = (px) => {
  for (let k = 1; k < HIGH.length; k++) {
    const [a, u] = HIGH[k - 1], [b, v] = HIGH[k]
    if (px <= b) return u + (v - u) * Math.min(1, Math.max(0, (px - a) / (b - a)))
  }
  return px * 0.11
}
// (The words' font has to be in first: it sets where the line's baseline is.)
ui.getBoundingClientRect()
await document.fonts.ready
// How far some pictures' middles are under their square's, in 36ths of it (as client/BubbleRow.SEAT):
// a car fills only the bottom half in Roblox's emoji font, whatever Chrome's own looks like.
const SEAT = { '🚗': 6.5, '🚙': 5, '🚜': 2, '🏁': 0.5, '📸': -2, '🕹️': 1, '🧽': 1, '🛏️': 6, '🚌': 4.5 }
const inks = {}
// How far a picture's middle is above its baseline, as a share of its size.
const ink = (text, font) => {
  if (inks[text] !== undefined) return inks[text]
  const c = document.createElement('canvas'); c.width = 400; c.height = 200
  const g = c.getContext('2d'); g.font = '100px ' + font; g.fillText(text, 20, 140)
  const d = g.getImageData(0, 0, 400, 200).data
  let top = -1, end = -1
  for (let y = 0; y < 200; y++) for (let x = 0; x < 400; x++) if (d[(y * 400 + x) * 4 + 3] > 60) { if (top < 0) top = y; end = y; break }
  return (inks[text] = top < 0 ? null : (140 - (top + end + 1) / 2) / 100)
}
const seatEmoji = () => { for (const t of document.querySelectorAll('span[data-label]')) {
  if (!/^\\p{Extended_Pictographic}[\\p{Extended_Pictographic}\\u{fe0f}\\u{200d}\\u{1f3fb}-\\u{1f3ff}]*$/u.test(t.textContent) || t.parentElement.style.alignItems !== 'center' || t.offsetParent === null) continue
  const px = parseFloat(t.style.fontSize), up = ink(t.textContent, t.style.fontFamily)
  if (up === null) continue
  const mark = document.createElement('i')
  Object.assign(mark.style, { display: 'inline-block', width: 0, height: 0 })
  t.append(mark)
  const was = t.getBoundingClientRect(), base = mark.getBoundingClientRect().bottom, box = t.parentElement.getBoundingClientRect()
  mark.remove()
  const pad = parseFloat(t.style.top) || 0
  const at = base - up * px - pad, want = box.top + box.height / 2 - high(px) + ((SEAT[t.textContent] ?? 0) * px * 14) / 15 / 36
  if (was.height) Object.assign(t.style, { position: 'relative', top: pad + want - at + 'px' })
} }
seatEmoji()
// A film (scene.frames: { cam, at: each actor's place, gui }): FRAME(i) draws one moment of it.
const vps = document.getElementById('ui')
window.FRAME = (i) => {
  const f = S.frames[i]
  cam.position.set(...f.cam.from); cam.lookAt(new T.Vector3(...f.cam.at)); cam.fov = f.cam.fov; cam.updateProjectionMatrix()
  const places = f.at ?? []
  places.forEach(([x, y, z, a, b, c, d, e, g, h, k, l], n) => { actors[n].matrix.set(a, b, c, x, d, e, g, y, h, k, l, z, 0, 0, 0, 1); actors[n].matrixWorldNeedsUpdate = true })
  sun.position.sub(sun.target.position); sun.target.position.set(...f.cam.at); sun.position.add(sun.target.position); sun.target.updateMatrixWorld()
  renderer.render(scene, cam)
  vps.textContent = ''
  const list = [].concat(f.gui.nodes)
  for (const [n] of list.map((n, i) => [n, i]).sort((a, b) => (a[0].z ?? 1) - (b[0].z ?? 1) || a[1] - b[1])) draw(n)
  seatEmoji()
}
window.DONE = true
</script></body></html>`

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [web, sceneFile, out, guiFile, cam] = process.argv.slice(2)
  await render({ web, scene: JSON.parse(readFileSync(sceneFile, 'utf8')), out, gui: guiFile && guiFile !== '-' ? JSON.parse(readFileSync(guiFile, 'utf8')) : null, camera: cam ? JSON.parse(cam) : undefined, ...(process.env.SIZE ? { width: +process.env.SIZE.split('x')[0], height: +process.env.SIZE.split('x')[1] } : {}) })
  console.log(`wrote ${out}`)
}
