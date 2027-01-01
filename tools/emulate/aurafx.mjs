// Plays Lucky Roll's auras over time, from the exact values the game uses (build/aura-looks.json,
// written by tools/emulate/auras.luau from client/Auras.LOOKS), on a stand-in player, and saves a
// short GIF of each. It runs each emitter the way Roblox does: its Rate, Lifetime, Speed,
// SpreadAngle, Acceleration, Drag, RotSpeed, Size and Color over life, the fade every aura uses,
// and LightEmission as Roblox blends it (the picture hides less of what's behind it as it rises).
// Rings, light pillars, crowns and lightning are beams wearing their pictures, laid down the beam
// (top at Attachment0) and sliding toward it, as in Roblox.
// The auras' own pictures (build/auratex, from tools/auratex/build.mjs: run it first) are used as
// they are, flipbooks included; Roblox's built-in sparkles/fire/smoke/glow are drawn stand-ins.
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
// STILLS=1: only one picture of each (no GIF), a second or so of play in: a quick look at them all.
const STILLS = !!process.env.STILLS
const SIZE = Number(process.env.SIZE ?? 420), FPS = Number(process.env.FPS ?? 30), SECONDS = STILLS ? 1 / 30 : Number(process.env.SECONDS ?? 2.4)

const dir = join(resolve(web), '.aura-fx')
mkdirSync(dir, { recursive: true })
const req = createRequire(join(resolve(web), 'package.json'))
const threeDir = dirname(req.resolve('three'))
for (const f of ['three.module.js', 'three.core.js']) copyFileSync(join(threeDir, f), join(dir, f))
const AURATEX = JSON.parse(readFileSync(join(ROOT, 'build/auratex/list.json'), 'utf8')).map((t) => t.key)
for (const k of AURATEX) copyFileSync(join(ROOT, 'build/auratex', `${k}.png`), join(dir, `${k}.png`))
const GRIDS = { leaf: 4, petal: 4, flame: 4, arc: 4, coin: 4, confetti: 4, puff: 4 }
// ZOOM=<n> zooms the camera in (2 = twice as close).
const ZOOM = Number(process.env.ZOOM ?? 1)

const MOTOR = JSON.parse(readFileSync(join(ROOT, 'tools/models/props/motor.json'), 'utf8')).filter((m) => m.name.startsWith('toy'))
const TOYS = Object.fromEntries(MOTOR.map((m) => [m.name, m.meshes]))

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
  } else if (kind.includes('shockwave')) {
    radial(62, [[0, 'rgba(255,255,255,0)'], [0.7, 'rgba(255,255,255,0)'], [0.86, 'rgba(255,255,255,1)'], [1, 'rgba(255,255,255,0)']])
  } else if (kind.includes('smoke')) {
    for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2, x = 64 + Math.cos(a) * 18, y = 64 + Math.sin(a) * 18; const gr = g.createRadialGradient(x, y, 0, x, y, 34); gr.addColorStop(0, 'rgba(255,255,255,.45)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = gr; g.fillRect(0, 0, 128, 128) }
  } else {
    radial(62, [[0, 'rgba(255,255,255,.9)'], [0.5, 'rgba(255,255,255,.35)'], [1, 'rgba(255,255,255,0)']])
  }
  const t = new T.CanvasTexture(cv); t.colorSpace = T.SRGBColorSpace; return t
}
const TOYS = ${JSON.stringify(TOYS)}
const texCache = {}
const OWN = new Set(${JSON.stringify(AURATEX)}), GRID = ${JSON.stringify(GRIDS)}
const loader = new T.TextureLoader()
window.loadOwn = async () => { for (const k of OWN) { const t = await loader.loadAsync('./' + k + '.png'); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; if (['ribbon', 'pillar', 'lanternfish', 'towerbeam', 'lavafall'].includes(k)) t.wrapS = t.wrapT = T.RepeatWrapping; texCache[k] = t } }
const lerp = (a, b, f) => a + (b - a) * f
const colorAt = (cols, f) => { const n = cols.length - 1; if (n === 0) return new T.Color(cols[0]); const x = Math.min(n, f * n), i = Math.min(n - 1, Math.floor(x)); return new T.Color(cols[i]).lerp(new T.Color(cols[i + 1]), x - i) }
// The fade every aura particle uses (client/Auras fade()): 1 -> .2 at 15% -> .35 at 75% -> 1.
const fade = (f) => f < 0.15 ? lerp(1, 0.2, f / 0.15) : f < 0.75 ? lerp(0.2, 0.35, (f - 0.15) / 0.6) : lerp(0.35, 1, (f - 0.75) / 0.25)
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const range = (r) => lerp(r[0], r[1], rnd())

// Roblox's blend: colour x alpha is added, and what's behind is dimmed by alpha x (1 - LightEmission).
function emit(m, le) {
  m.transparent = true; m.depthWrite = false; m.fog = false; m.side = T.DoubleSide
  m.blending = T.CustomBlending; m.blendSrc = T.OneFactor; m.blendDst = T.OneMinusSrcAlphaFactor
  m.onBeforeCompile = (sh) => {
    sh.uniforms.le = { value: le }
    sh.fragmentShader = 'uniform float le;\\n' + sh.fragmentShader.replace(/}\\s*$/, 'gl_FragColor = vec4(gl_FragColor.rgb * gl_FragColor.a, gl_FragColor.a * (1.0 - le)); }')
  }
  return m
}
// A beam along points, facing the camera, wearing a picture: its top at the first point, repeated
// \`times\` down the beam and slid toward the start by \`slide\`.
function beam(pts, key, width, colorsAt, opAt, cam, le, times, slide) {
  const pos = [], col = [], uv = [], idx = [], n = pts.length - 1
  pts.forEach((p, i) => {
    const a = pts[Math.max(0, i - 1)], b = pts[Math.min(n, i + 1)], f = i / n
    const side = b.clone().sub(a).cross(cam.position.clone().sub(p)).normalize().multiplyScalar(width(f) / 2)
    const c = colorsAt(f), op = opAt(f)
    for (const [q, x] of [[p.clone().sub(side), 0], [p.clone().add(side), 1]]) { pos.push(q.x, q.y, q.z); col.push(c.r, c.g, c.b, op); uv.push(x, 1 - f * times - slide) }
    if (i) idx.push(i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2)
  })
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new T.Float32BufferAttribute(col, 4)); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); g.setIndex(idx)
  return new T.Mesh(g, emit(new T.MeshBasicMaterial({ map: texCache[key], vertexColors: true }), le))
}
const FEET = -2.9
window.play = (look, frames, fps, warm) => {
  const scene = new T.Scene()
  const night = ${!!process.env.NIGHT}, sky = night ? '#16243a' : '#9fd0f5' // (NIGHT=1: after dark)
  scene.background = new T.Color(sky)
  scene.fog = new T.Fog(sky, 40, 90)
  scene.add(new T.HemisphereLight('#ffffff', '#8a8070', night ? 0.55 : 1.6))
  const sun = new T.DirectionalLight('#fff4dc', night ? 0.35 : 1.6); sun.position.set(8, 20, 12); scene.add(sun)
  const ground = new T.Mesh(new T.PlaneGeometry(200, 200), new T.MeshLambertMaterial({ color: '#c9c2b4' })); ground.rotation.x = -Math.PI / 2; scene.add(ground)
  // The hub plaza's stone underfoot. A stand-in player, root at y 3 (as a Roblox R6 rig).
  const box = (w, h, d, x, y, z, c) => { const m = new T.Mesh(new T.BoxGeometry(w, h, d), new T.MeshLambertMaterial({ color: c })); m.position.set(x, y, z); scene.add(m); return m }
  box(2, 2, 1, 0, 3, 0, '#2f6fd6'); box(1, 2, 1, -0.5, 1, 0, '#253a5e'); box(1, 2, 1, 0.5, 1, 0, '#253a5e'); box(1, 2, 1, -1.5, 3, 0, '#f5c99b'); box(1, 2, 1, 1.5, 3, 0, '#f5c99b')
  const head = new T.Mesh(new T.SphereGeometry(0.62, 24, 16), new T.MeshLambertMaterial({ color: '#f5c99b' })); head.position.set(0, 4.6, 0); scene.add(head)
  const cam = new T.PerspectiveCamera(42, 1, 0.1, 200); cam.position.set(0, 9.5, 13); cam.lookAt(0, 3.4, 0); cam.zoom = ${ZOOM}; cam.updateProjectionMatrix()
  const ROOT = new T.Vector3(0, 3, 0)
  const ringPts = (R, k, half, P) => new T.CubicBezierCurve3(...(half ? [P(R, 0), P(R, -k), P(-R, -k), P(-R, 0)] : [P(-R, 0), P(-R, k), P(R, k), P(R, 0)])).getPoints(24)
  // The crown: points of light, tall and short in turn, on a thin band.
  if (look.crown) {
    const c = look.crown
    for (let i = 0; i < c.n; i++) {
      const a = i / c.n * Math.PI * 2, tall = i % 2 ? 0.85 : 1.25, x = Math.cos(a), z = Math.sin(a), y = 4.6 + 0.42
      const col = new T.Color(c.colors[i % c.colors.length])
      scene.add(beam([new T.Vector3(x * (c.r + tall * 0.22), y + tall, z * (c.r + tall * 0.22)), new T.Vector3(x * c.r, y, z * c.r)], 'spike', () => 0.95, () => col, () => 1, cam, 0.45, 1, 0))
    }
    for (const half of [0, 1]) scene.add(beam(ringPts(c.r, c.r * 4 / 3, half, (x, z) => new T.Vector3(x, 5.05, z)), 'ribbon', () => 0.5, () => new T.Color(c.colors[0]), () => 1, cam, 0.45, 1, 0))
  }
  // Pillars, rings (rebuilt each frame as they turn and flow).
  const flows = []
  const drawFlows = (t) => {
    for (const m of flows) { scene.remove(m); m.geometry.dispose(); m.material.dispose() }
    flows.length = 0
    const add = (m) => { scene.add(m); flows.push(m) }
    for (const pl of look.pillars || []) {
      const pts = []; for (let i = 0; i <= 25; i++) { const a = ((pl.spin || 0) * t + (pl.start || 0)) * Math.PI * 2, q = (pl.lean || 0) * i / 25; pts.push(new T.Vector3(pl.x + Math.cos(a) * q, ROOT.y + FEET + pl.height * i / 25, pl.z + Math.sin(a) * q)) }
      const tr = (f) => f < 0.05 ? lerp(0.95, 0.6, f / 0.05) : f < 0.5 ? lerp(0.6, 0.8, (f - 0.05) / 0.45) : lerp(0.8, 1, (f - 0.5) / 0.5)
      if (pl.fall) { add(beam(pts, 'lavafall', (f) => pl.width * (1 - 0.3 * f), () => new T.Color('#ffffff'), (f) => f < 0.3 ? 1 - f / 3 : 0.9 * (1 - f) / 0.7, cam, 0.15, Math.max(1, Math.round(pl.height / 7)), t * 2)); continue }
      const w = pl.width * 2 + 0.3
      add(beam(pts, pl.lean ? 'towerbeam' : 'pillar', (f) => lerp(w, pl.wide || w / 2, f), (f) => colorAt(pl.colors, f), (f) => 1 - tr(f), cam, 0.45, Math.max(1, Math.round(pl.height / 25)), t * 0.12))
    }
    for (const r of look.rings || []) {
      const f = new T.Matrix4().makeTranslation(0, ROOT.y + r.y, 0).multiply(new T.Matrix4().makeRotationY((r.spin || 0) * t * Math.PI * 2)).multiply(new T.Matrix4().makeRotationX((r.tilt || 0) * Math.PI / 180))
      // (Its halves meet nearest and farthest from the camera, as client/Auras turns them.)
      const eye = cam.position.clone().applyMatrix4(f.clone().invert())
      f.multiply(new T.Matrix4().makeRotationY(-Math.atan2(eye.z, eye.x)))
      const P = (x, z) => new T.Vector3(x, 0, z).applyMatrix4(f), w = r.tex ? r.width : r.width * 3 + 0.5, flow = (r.speed || 0.35) * ((r.spin || 0) < 0 ? -1 : 1)
      for (const half of [0, 1]) add(beam(ringPts(r.r, r.r * 4 / 3, half, P), r.tex || 'ribbon', () => w, (q) => colorAt(r.colors, half ? 1 - q : q), () => 1, cam, 0.3, 1, t * flow))
    }
  }
  // Lightning: three short beams zigzagging from high on one side down to the ground.
  const bolts = []
  if (look.bolts) for (let i = 0; i < look.bolts.n; i++) bolts.push({ nextAt: 0, offAt: 0, mesh: null })
  const drawBolts = (now) => {
    for (const b of bolts) {
      if (now >= b.nextAt) {
        if (b.mesh) scene.remove(b.mesh)
        // As client/Auras: 6 joints from the storm cloud (y 4.4) down to the ground, a core and glow.
        const a = -Math.PI / 2 + (rnd() < 0.5 ? -1 : 1) * (0.75 + rnd() * 0.65), r = look.bolts.r, pts = [], n = 6
        for (let j = 0; j < n; j++) { const f = j / (n - 1), jit = j === 0 || j === n - 1 ? 0 : (rnd() - 0.5) * 1.2, rr = r * Math.min(1, ((look.bolts.top || 4.4) > 5 ? 0.25 : 0.95) + f * 1.5) + jit; pts.push(new T.Vector3(Math.cos(a + jit * 0.25) * rr, ROOT.y + (look.bolts.top || 4.4) - f * ((look.bolts.top || 4.4) + 2.85), Math.sin(a + jit * 0.25) * rr)) }
        b.mesh = new T.Group(); scene.add(b.mesh)
        for (let j = 0; j < n - 1; j++) {
          const d = pts[j + 1].clone().sub(pts[j]), line = []
          for (let q = 0; q <= 10; q++) line.push(pts[j].clone().addScaledVector(d, -0.0556 + q / 10 * 1.1112))
          b.mesh.add(beam(line, 'beam', () => 0.75, (f) => colorAt(look.bolts.colors, f), (f) => Math.min(f / (j ? 0.1 : 0.9), (1 - f) / 0.1, 1), cam, 0.7, 1, 0))
        }
        b.offAt = now + 0.2; b.nextAt = now + 0.3 + rnd() * 0.6
      } else if (now >= b.offAt && b.mesh) { scene.remove(b.mesh); b.mesh = null }
    }
  }
  // Emitters: the body's own, and each orbiter's (which move).
  const orbitAt = (o, i, t) => { const a = (o.speed * t + (o.start || 0) + i / o.n) * Math.PI * 2; return new T.Vector3(Math.cos(a) * o.r, 0, Math.sin(a) * o.r).applyEuler(new T.Euler((o.tilt || 0) * Math.PI / 180, 0, 0)).add(new T.Vector3(0, o.y, 0)) }
  const ems = look.emit.map((e) => ({ e, at: () => new T.Vector3(...e.at), acc: e.turn != null ? 1 : 0, parts: [] }))
  for (const o of look.orbits || []) for (let i = 0; i < o.n; i++) for (const e of o.emit) ems.push({ e, at: (t) => orbitAt(o, i, t), acc: 0, parts: [] })
  // An orbiter's own lamp: one picture at its head.
  const lamps = []
  for (const o of look.orbits || []) if (o.lamp) for (let i = 0; i < o.n; i++) {
    const sp = new T.Sprite(new T.SpriteMaterial({ map: texCache[o.lamp.tex] ??= tex(o.lamp.tex), color: o.lamp.color, transparent: true, depthWrite: false }))
    sp.scale.set(o.lamp.size, o.lamp.size, 1); sp.renderOrder = 2; scene.add(sp); lamps.push({ sp, o, i })
  }
  // Its little cars of light (Toy), from the baked meshes, each with its ribbon.
  const toys = []
  for (const o of look.orbits || []) if (o.toys) for (let i = 0; i < o.n; i++) {
    const c = o.toys[i % o.toys.length], g = new T.Group()
    for (const m of TOYS[c.model]) {
      const geo = new T.BufferGeometry()
      geo.setAttribute('position', new T.Float32BufferAttribute(m.pos, 3)); geo.setIndex(m.idx); geo.translate(m.at[0], m.at[1] - 0.35, m.at[2])
      g.add(new T.Mesh(geo, new T.MeshBasicMaterial({ color: m.look.c === '#ffffff' ? c.color : c.deep })))
    }
    scene.add(g); toys.push({ g, o, i, c, ribbon: null })
  }
  const driveAt = (g, o, i, t) => { const a = orbitAt(o, i, t), b = orbitAt(o, i, t + 0.02); g.position.copy(ROOT).add(a); g.lookAt(ROOT.clone().add(a).multiplyScalar(2).sub(ROOT).sub(b)); g.rotateZ(o.speed > 0 ? -0.16 : 0.16) }
  const drawToys = (t) => {
    for (const q of toys) {
      driveAt(q.g, q.o, q.i, t)
      if (q.ribbon) { scene.remove(q.ribbon); q.ribbon.geometry.dispose() }
      const line = []
      for (let k = 0; k <= 16; k++) line.push(ROOT.clone().add(orbitAt(q.o, q.i, t - 0.27 - (k / 16) * 1.1)))
      q.ribbon = beam(line, 'beam', (f) => 1 * (1 - 0.85 * f), (f) => colorAt([q.c.color, q.c.deep], f), (f) => 0.75 * (1 - f), cam, 0.5, 1, 0)
      scene.add(q.ribbon)
    }
  }
  for (const em of ems) em.map = texCache[em.e.tex] ??= tex(em.e.tex)
  const dt = 1 / fps
  let t = 0
  const step = () => {
    t += dt
    for (const em of ems) {
      const e = em.e
      em.acc += e.rate * dt
      while (em.acc >= 1) {
        em.acc -= 1
        const s = e.spread * Math.PI / 180
        const dir = new T.Vector3(0, 1, 0).applyEuler(new T.Euler((rnd() * 2 - 1) * s, 0, (rnd() * 2 - 1) * s))
        const mat = (e.flat ? T.MeshBasicMaterial : T.SpriteMaterial)
        const grid = GRID[e.tex]
        let map = em.map
        if (grid) { map = em.map.clone(); map.repeat.set(1 / grid, 1 / grid); map.needsUpdate = true }
        const m = emit(new mat({ map }), e.light)
        // A flat one lies on the ground, facing up (VelocityPerpendicular, moving up).
        const sp = e.flat ? new T.Mesh(new T.PlaneGeometry(1, 1), m) : new T.Sprite(m)
        if (e.flat) sp.rotation.x = -Math.PI / 2
        scene.add(sp)
        em.parts.push({ sp, pos: ROOT.clone().add(em.at(t)), vel: dir.multiplyScalar(range(e.speed)), age: 0, life: range(e.life), rot: e.turn != null || !e.spin ? 0 : rnd() * Math.PI * 2, spin: (e.turn ?? (rnd() * 2 - 1) * (e.spin || 0)) * Math.PI / 180, frame0: Math.floor(rnd() * 16), fps: (e.flip || (e.tex === 'flame' ? 18 : 10)) * lerp(0.7, 1.3, rnd()), grid })
      }
      for (const p of em.parts) {
        p.age += dt
        p.vel.add(new T.Vector3(...e.accel).multiplyScalar(dt)).multiplyScalar(Math.pow(2, -e.drag * dt))
        p.pos.addScaledVector(p.vel, dt); p.rot += p.spin * dt
      }
      em.parts = em.parts.filter((p) => { if (p.age < p.life) return true; scene.remove(p.sp); p.sp.material.dispose(); return false })
      const fk = e.fade || [1, 0.2, 0.35, 1]
      const keysAt = (keys, f) => { for (let i = 1; i < keys.length; i++) if (f <= keys[i][0]) return lerp(keys[i - 1][1], keys[i][1], (f - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0] || 1)); return keys[keys.length - 1][1] }
      const fadeOf = (f) => e.fadeKeys ? keysAt(e.fadeKeys, f) : f < 0.15 ? lerp(fk[0], fk[1], f / 0.15) : f < 0.75 ? lerp(fk[1], fk[2], (f - 0.15) / 0.6) : lerp(fk[2], fk[3], (f - 0.75) / 0.25)
      for (const p of em.parts) {
        const f = p.age / p.life, sz = (e.sizeKeys ? keysAt(e.sizeKeys, f) * e.size[0] : lerp(e.size[0], e.size[1], f)), c = colorAt(e.colors, f)
        if (p.grid) { const fr = e.tex === 'puff' ? Math.min(15, Math.floor(f * 16)) : Math.floor(p.frame0 + p.age * p.fps) % 16; p.sp.material.map.offset.set((fr % 4) / 4, 1 - (Math.floor(fr / 4) + 1) / 4) }
        p.sp.position.copy(p.pos); if (e.tex === 'flame') p.sp.position.addScaledVector(cam.position.clone().sub(p.pos).normalize(), 1.4); p.sp.scale.set(sz, sz, 1)
        p.sp.material.color.copy(c); p.sp.material.opacity = 1 - fadeOf(f)
        if (e.flat) p.sp.rotation.z = p.rot; else if (e.along) { const a = p.pos.clone().project(cam), b = p.pos.clone().addScaledVector(p.vel, 0.05).project(cam); p.sp.material.rotation = Math.atan2(b.y - a.y, b.x - a.x) - Math.PI / 2 } else p.sp.material.rotation = p.rot
      }
    }
    for (const l of lamps) l.sp.position.copy(ROOT.clone().add(orbitAt(l.o, l.i, t)))
    drawFlows(t); drawBolts(t); drawToys(t)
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
tab.on('pageerror', (e) => console.error(String(e)))
tab.on('console', (m) => { if (m.type() === 'error') console.error(m.text().slice(0, 400)) })
await tab.goto(`http://localhost:${port}/`)
await tab.waitForFunction(() => window.ready, null, { timeout: 15000 })
await tab.evaluate(() => window.loadOwn())
for (const id of ids) {
  const frames = await tab.evaluate(([l, n, fps]) => window.play(l, n, fps, 2.5), [looks[id], Math.round(SECONDS * FPS), FPS])
  const fdir = join(ROOT, 'build', `aura-${id}-frames`)
  rmSync(fdir, { recursive: true, force: true }); mkdirSync(fdir, { recursive: true })
  frames.forEach((d, i) => writeFileSync(join(fdir, `${String(i).padStart(3, '0')}.png`), Buffer.from(d.split(',')[1], 'base64')))
  copyFileSync(join(fdir, `${String(Math.floor(frames.length / 2)).padStart(3, '0')}.png`), join(ROOT, 'build', `aura-${id}.png`))
  if (STILLS) continue
  // A label strip under the picture: the aura's name, tier and odds come from the menu, not here.
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(FPS), '-i', join(fdir, '%03d.png'), '-vf', 'split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a', '-loop', '0', join(ROOT, 'build', `aura-${id}.gif`)])
  console.log(`aura-${id}.gif: ${frames.length} frames`)
}
await browser.close(); server.close()
