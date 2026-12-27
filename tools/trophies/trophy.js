// The event trophies (shared/EventDefs): models and their elemental effects, in three.js. Drawn by
// bake.mjs into the animated pictures the game shows (tools/trophies/art), and by the previews.
import * as THREE from 'three'
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js'
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js'
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js'
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js'

// Seconds the effects take to loop (the bake uses LOOP).
let L = 3
export function setLoop(v) { L = v }
const TAU = Math.PI * 2
const V = (x, y, z) => new THREE.Vector3(x, y, z)
const hash = (n) => { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s) }

// ── sprite pictures ──────────────────────────────────────────────────────────
function tex(draw, size = 128) {
  const c = document.createElement('canvas'); c.width = c.height = size
  const g = c.getContext('2d'); draw(g, size)
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t
}
// A white picture whose alpha is worked out pixel by pixel (x and y from -1 to 1).
function pix(f, size = 256) {
  return tex((g) => {
    const im = g.createImageData(size, size)
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
      const u = (x + 0.5) / size * 2 - 1, v = (y + 0.5) / size * 2 - 1, k = (y * size + x) * 4
      const edge = Math.min(1, Math.max(0, (1 - Math.max(Math.abs(u), Math.abs(v))) / 0.12))
      im.data[k] = im.data[k + 1] = im.data[k + 2] = 255; im.data[k + 3] = Math.round(255 * Math.min(1, f(u, v)) * edge)
    }
    g.putImageData(im, 0, 0)
  }, size)
}
const T = {
  glow: tex((g, s) => { const r = g.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2); r.addColorStop(0, 'rgba(255,255,255,1)'); r.addColorStop(0.25, 'rgba(255,255,255,0.6)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, s, s) }),
  flame: tex((g, s) => { // soft teardrop
    for (let i = 0; i < 40; i++) { const k = i / 40; const r = g.createRadialGradient(s / 2, s * (0.62 - 0.3 * k), 0, s / 2, s * (0.62 - 0.3 * k), s * 0.38 * (1 - k)); r.addColorStop(0, `rgba(255,255,255,${0.09})`); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, s, s) }
  }),
  // a glint: a small white-hot heart, four fine rays drawn out to nothing, a breath of glow
  star: pix((x, y) => { const d = Math.hypot(x, y), ray = (a, b) => Math.exp(-((b / (0.012 + 0.035 * (1 - Math.abs(a)) ** 2)) ** 2)) * Math.max(0, 1 - Math.abs(a)) ** 1.6; return 1.1 * Math.exp(-((d / 0.1) ** 2)) + 0.3 * Math.exp(-((d / 0.26) ** 2)) + 0.95 * (ray(x, y) + ray(y, x)) }),
  flake: tex((g, s) => { g.translate(s / 2, s / 2); g.strokeStyle = 'white'; g.lineCap = 'round'; g.lineWidth = s * 0.05; g.shadowColor = 'white'; g.shadowBlur = s * 0.06; for (let i = 0; i < 6; i++) { g.save(); g.rotate(i * Math.PI / 3); g.beginPath(); g.moveTo(0, 0); g.lineTo(0, -s * 0.42); for (const d of [0.18, 0.3]) { g.moveTo(0, -s * d); g.lineTo(s * 0.1, -s * (d + 0.1)); g.moveTo(0, -s * d); g.lineTo(-s * 0.1, -s * (d + 0.1)) } g.stroke(); g.restore() } }),
  smoke: tex((g, s) => { for (let i = 0; i < 14; i++) { const x = s / 2 + (hash(i) - 0.5) * s * 0.4, y = s / 2 + (hash(i + 9) - 0.5) * s * 0.4; const r = g.createRadialGradient(x, y, 0, x, y, s * 0.3); r.addColorStop(0, 'rgba(255,255,255,0.18)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, s, s) } }),
  confetti: tex((g, s) => { g.fillStyle = 'white'; g.beginPath(); g.roundRect(s * 0.3, s * 0.12, s * 0.4, s * 0.76, s * 0.06); g.fill() }),
  ring: pix((x, y) => { const d = Math.hypot(x, y); return Math.exp(-(((d - 0.78) / 0.035) ** 2)) + 0.4 * Math.exp(-(((d - 0.78) / 0.11) ** 2)) }),
}

// A pool of additive sprites; set(i, pos, size, color, alpha).
class Sprites {
  constructor(parent, map, n, blending = THREE.AdditiveBlending) {
    this.list = []
    for (let i = 0; i < n; i++) {
      // (A ring lies flat on the plinth; everything else faces the camera.)
      const o = { map, blending, transparent: true, depthWrite: false, color: 0xffffff }
      const s = map === T.ring ? new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ ...o, side: THREE.DoubleSide })) : new THREE.Sprite(new THREE.SpriteMaterial(o))
      if (map === T.ring) s.rotation.x = -Math.PI / 2
      this.k = map === T.star ? 1.9 : 1 // (a glint is mostly its fine rays)
      s.visible = false; parent.add(s); this.list.push(s)
    }
  }
  set(i, p, size, color, a, rot = 0) {
    const s = this.list[i]; s.visible = a > 0.003; s.position.copy(p); s.scale.set(size * this.k, size * this.k, 1)
    s.material.color.set(color); s.material.opacity = Math.min(1, a); s.material.rotation = rot
  }
}

// A soft glowing line of light: a strip that always faces the camera, brightest along its middle and
// fading smoothly to nothing at both sides, so a swirl reads as one continuous ribbon (sprites in a
// row read as dots, Kegan 2026-12-21). set(i, pos, width, color, alpha) for each of its n points.
class Ribbon {
  constructor(parent, n, { closed = false, core = 0.6 } = {}) {
    this.n = n; this.closed = closed
    const m = closed ? n + 1 : n
    const f = (k) => new THREE.BufferAttribute(new Float32Array(m * 2 * k), k)
    const g = new THREE.BufferGeometry()
    this.at = { position: f(3), tang: f(3), side: f(1), width: f(1), col: f(3), alpha: f(1) }
    for (const [k, a] of Object.entries(this.at)) g.setAttribute(k, a)
    const idx = []
    for (let i = 0; i < m - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2) }
    g.setIndex(idx)
    for (let i = 0; i < m; i++) { this.at.side.array[i * 2] = -1; this.at.side.array[i * 2 + 1] = 1 }
    this.m = m; this.pts = Array.from({ length: n }, () => ({ p: V(0, 0, 0), w: 0, c: new THREE.Color(), a: 0 }))
    const mat = new THREE.ShaderMaterial({
      uniforms: { core: { value: core } },
      vertexShader: `attribute vec3 tang; attribute float side, width, alpha; attribute vec3 col;
        varying float vSide, vA; varying vec3 vC;
        void main() {
          vec4 mv = modelViewMatrix * vec4(position, 1.0);
          vec3 t = (modelViewMatrix * vec4(tang, 0.0)).xyz;
          float sc = length(modelViewMatrix[0].xyz);
          vec3 s = cross(t, normalize(-mv.xyz)); float l = length(s);
          s = l > 1e-5 ? s / l : vec3(0.0, 1.0, 0.0);
          mv.xyz += s * side * width * 0.5 * sc;
          vSide = side; vA = alpha; vC = col;
          gl_Position = projectionMatrix * mv;
        }`,
      fragmentShader: `uniform float core; varying float vSide, vA; varying vec3 vC;
        void main() {
          float d = vSide * vSide;
          float g = exp(-d * 4.5) - exp(-4.5);
          float c = exp(-d * 22.0);
          gl_FragColor = vec4(vC * (g + c * core) * vA, 1.0);
        }`,
      blending: THREE.AdditiveBlending, transparent: true, depthWrite: false, side: THREE.DoubleSide,
    })
    this.mesh = new THREE.Mesh(g, mat); this.mesh.frustumCulled = false; parent.add(this.mesh)
  }
  set(i, p, w, color, a) { const q = this.pts[i]; q.p.copy(p); q.w = w; q.c.set(color); q.a = Math.max(0, a) }
  update() {
    const { n, m, pts, at } = this, T = V(0, 0, 0)
    for (let j = 0; j < m; j++) {
      const i = j % n, q = pts[i]
      const prev = pts[this.closed ? (i - 1 + n) % n : Math.max(0, i - 1)].p, next = pts[this.closed ? (i + 1) % n : Math.min(n - 1, i + 1)].p
      T.subVectors(next, prev).normalize()
      for (let s = 0; s < 2; s++) {
        const k = j * 2 + s
        at.position.setXYZ(k, q.p.x, q.p.y, q.p.z); at.tang.setXYZ(k, T.x, T.y, T.z)
        at.width.setX(k, q.w); at.col.setXYZ(k, q.c.r, q.c.g, q.c.b); at.alpha.setX(k, q.a)
      }
    }
    for (const a of Object.values(at)) if (a !== at.side) a.needsUpdate = true
  }
}

// ── trophy parts ─────────────────────────────────────────────────────────────
function lathe(pts, mat, seg = 64) {
  return new THREE.Mesh(new THREE.LatheGeometry(pts.map(([x, y]) => new THREE.Vector2(x, y)), seg), mat)
}
function extrude(shape, depth, mat, bevel = 0.04) {
  const g = new THREE.ExtrudeGeometry(shape, { depth, bevelEnabled: true, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 4, curveSegments: 24 })
  g.center(); return new THREE.Mesh(g, mat)
}
function starShape(n, r1, r2) {
  const s = new THREE.Shape()
  for (let i = 0; i <= n * 2; i++) { const a = (i / (n * 2)) * TAU + Math.PI / 2; const r = i % 2 ? r2 : r1; const x = Math.cos(a) * r, y = Math.sin(a) * r; i ? s.lineTo(x, y) : s.moveTo(x, y) }
  return s
}
function boltShape() {
  const p = [[0.12, 0.62], [-0.22, 0.02], [0.0, 0.02], [-0.14, -0.62], [0.24, 0.08], [0.02, 0.08], [0.2, 0.62]]
  const s = new THREE.Shape(); p.forEach(([x, y], i) => i ? s.lineTo(x, y) : s.moveTo(x, y)); return s
}
function flameShape() {
  const s = new THREE.Shape(); s.moveTo(0, -0.45)
  s.bezierCurveTo(0.42, -0.45, 0.42, 0.0, 0.2, 0.2); s.bezierCurveTo(0.26, 0.05, 0.12, -0.02, 0.1, 0.05)
  s.bezierCurveTo(0.2, 0.3, 0.05, 0.5, 0.0, 0.7); s.bezierCurveTo(-0.08, 0.45, -0.3, 0.38, -0.2, 0.12)
  s.bezierCurveTo(-0.28, 0.2, -0.34, 0.08, -0.32, 0.0); s.bezierCurveTo(-0.42, -0.25, -0.25, -0.45, 0, -0.45); return s
}
// A chequered racing flag on a pole (the campaign chapters' trophies). The cloth is a strip of
// segments so the effects can wave it (userData.cloth); the pole stands on the cup's rim.
function chequer(cols = 8, rows = 5) {
  const c = document.createElement('canvas'); c.width = cols * 16; c.height = rows * 16; const g = c.getContext('2d')
  for (let i = 0; i < cols; i++) for (let j = 0; j < rows; j++) { g.fillStyle = (i + j) % 2 ? '#1a1c22' : '#bfc4cd'; g.fillRect(i * 16, j * 16, 16, 16) }
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t
}
function flagTop(metal, gem) {
  const g = new THREE.Group()
  const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.04, 1.1, 16), metal); pole.position.set(-0.3, 0.2, 0); g.add(pole)
  const knob = new THREE.Mesh(new THREE.SphereGeometry(0.075, 20, 12), gem); knob.position.set(-0.3, 0.78, 0); g.add(knob)
  const geo = new THREE.PlaneGeometry(0.78, 0.48, 24, 6)
  geo.userData.rest = Float32Array.from(geo.attributes.position.array)
  const cloth = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: chequer(), side: THREE.DoubleSide, roughness: 0.55, metalness: 0 }))
  cloth.position.set(0.1, 0.5, 0); g.add(cloth)
  g.userData.cloth = cloth
  return g
}
// Waves the flag's cloth: a travelling ripple that grows towards the free end.
export function wave(cloth, t) {
  const p = cloth.geometry.attributes.position, rest = cloth.geometry.userData.rest
  for (let i = 0; i < p.count; i++) { const x = rest[i * 3] + 0.39, y = rest[i * 3 + 1]; p.setZ(i, Math.sin(x * 7 - (t / L) * TAU * 2 + y * 1.5) * 0.07 * x * 1.6) }
  p.needsUpdate = true; cloth.geometry.computeVertexNormals()
}

function snowflakeTop(mat) {
  const g = new THREE.Group()
  for (let i = 0; i < 6; i++) {
    const arm = new THREE.Group(); arm.rotation.z = i * Math.PI / 3
    const main = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.62, 0.08), mat); main.position.y = 0.31; arm.add(main)
    for (const d of [0.25, 0.42]) for (const sgn of [-1, 1]) { const b = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.2, 0.06), mat); b.position.set(sgn * 0.06, d + 0.06, 0); b.rotation.z = -sgn * 0.8; arm.add(b) }
    const tip = new THREE.Mesh(new THREE.OctahedronGeometry(0.07), mat); tip.position.y = 0.64; arm.add(tip)
    g.add(arm)
  }
  g.add(new THREE.Mesh(new THREE.IcosahedronGeometry(0.14, 1), mat)); return g
}
function hornCrown(mat, gem) {
  const g = new THREE.Group()
  g.add(lathe([[0, 0], [0.3, 0], [0.34, 0.08], [0.3, 0.2], [0, 0.2]], mat))
  for (let i = 0; i < 5; i++) { const a = i / 5 * TAU; const h = new THREE.Mesh(new THREE.ConeGeometry(0.07, 0.42, 16), mat); h.position.set(Math.cos(a) * 0.26, 0.36, Math.sin(a) * 0.26); h.rotation.set(Math.sin(a) * 0.35, 0, -Math.cos(a) * 0.35); g.add(h); const j = new THREE.Mesh(new THREE.OctahedronGeometry(0.05), gem); j.position.set(Math.cos(a) * 0.33, 0.12, Math.sin(a) * 0.33); g.add(j) }
  const orb = new THREE.Mesh(new THREE.SphereGeometry(0.13, 32, 16), gem); orb.position.y = 0.33; g.add(orb); return g
}

// A little town skyline (the Top Town Trophy): gold buildings of different heights, lit windows
// front and back, a tall tower in the middle wearing a small crown.
function townTop(metal, gem) {
  const g = new THREE.Group()
  // (a satin finish: flat gold fronts facing the key light would flare in the bloom)
  const mat = metal.clone(); mat.roughness = 0.5; mat.metalness = 0.55; mat.envMapIntensity = 0.5
  // windows lit softly (dozens of full-glow windows bloom into one white blob)
  const lit = gem.clone(); lit.emissiveIntensity = 0.45
  g.add(lathe([[0, 0], [0.5, 0], [0.54, 0.05], [0.5, 0.1], [0, 0.1]], mat))
  const B = [[-0.4, 0.42, 0.2, 0.05], [-0.2, 0.68, 0.2, -0.06], [0, 1.0, 0.24, 0], [0.21, 0.58, 0.2, -0.04], [0.41, 0.36, 0.2, 0.06]]
  for (const [x, h, w, z] of B) {
    const b = new THREE.Mesh(new RoundedBoxGeometry(w, h, 0.22, 2, 0.025), mat); b.position.set(x, 0.1 + h / 2, z); g.add(b)
    const rows = Math.max(1, Math.floor((h - 0.12) / 0.14))
    for (let r = 0; r < rows; r++) for (const c of [-1, 1]) for (const side of [1, -1]) {
      const win = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.07, 0.02), lit)
      win.position.set(x + c * w * 0.22, 0.1 + 0.12 + r * 0.14, z + side * 0.115); g.add(win)
    }
  }
  // the tower's spire and its crown
  const spire = new THREE.Mesh(new THREE.ConeGeometry(0.09, 0.22, 4), mat); spire.position.set(0, 1.21, 0); spire.rotation.y = Math.PI / 4; g.add(spire)
  const crown = hornCrown(mat, gem); crown.scale.setScalar(0.62); crown.position.set(0, 1.3, 0); g.add(crown)
  return g
}

// A skull: cranium, cheekbones, jaw with teeth, dark sockets with glowing eyes. horns adds curled
// demon horns.
function skullTop(bone, eye, dark, horns) {
  const g = new THREE.Group()
  const cr = new THREE.Mesh(new THREE.SphereGeometry(0.34, 40, 28), bone); cr.scale.set(1, 0.95, 1.08); cr.position.y = 0.12; g.add(cr)
  const face = new THREE.Mesh(new RoundedBoxGeometry(0.5, 0.3, 0.36, 4, 0.1), bone); face.position.set(0, -0.08, 0.12); g.add(face)
  for (const s of [-1, 1]) {
    const cheek = new THREE.Mesh(new THREE.SphereGeometry(0.1, 20, 14), bone); cheek.scale.set(1.2, 0.8, 1); cheek.position.set(s * 0.2, -0.06, 0.22); g.add(cheek)
    const sock = new THREE.Mesh(new THREE.SphereGeometry(0.105, 24, 16), dark); sock.scale.set(1, 0.9, 0.5); sock.position.set(s * 0.13, 0.04, 0.3); g.add(sock)
    const e = new THREE.Mesh(new THREE.SphereGeometry(0.045, 16, 10), eye); e.position.set(s * 0.13, 0.04, 0.34); g.add(e)
    const brow = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.03, 10, 24, Math.PI), bone); brow.position.set(s * 0.13, 0.05, 0.31); brow.rotation.z = s * 0.15; g.add(brow)
  }
  const nose = new THREE.Mesh(new THREE.ConeGeometry(0.05, 0.1, 3), dark); nose.rotation.set(Math.PI, 0, 0); nose.position.set(0, -0.08, 0.31); g.add(nose)
  const jaw = new THREE.Mesh(new RoundedBoxGeometry(0.38, 0.12, 0.28, 3, 0.05), bone); jaw.position.set(0, -0.3, 0.14); g.add(jaw)
  for (let i = 0; i < 6; i++) { const x = -0.125 + i * 0.05; for (const [y, z] of [[-0.2, 0.28], [-0.25, 0.27]]) { const t = new RoundedBoxGeometry(0.04, 0.05, 0.03, 2, 0.01); const m = new THREE.Mesh(t, bone); m.position.set(x, y, z); g.add(m) } }
  const gap = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.012, 0.02), dark); gap.position.set(0, -0.225, 0.285); g.add(gap)
  if (horns) for (const s of [-1, 1]) {
    const pts = [V(s * 0.26, 0.26, 0.0), V(s * 0.46, 0.42, -0.04), V(s * 0.58, 0.66, 0.02), V(s * 0.5, 0.9, 0.08), V(s * 0.36, 1.0, 0.06)]
    const curve = new THREE.CatmullRomCurve3(pts)
    const geo = new THREE.TubeGeometry(curve, 48, 0.11, 16, false)
    // taper: shrink each ring toward the tip
    const pos = geo.attributes.position, rings = 49, per = 17
    for (let r = 0; r < rings; r++) { const u = r / (rings - 1); const c = curve.getPoint(u); const k = 1 - u * 0.85; for (let j = 0; j < per; j++) { const i = r * per + j; if (i >= pos.count) break; const v = V(pos.getX(i), pos.getY(i), pos.getZ(i)).sub(c).multiplyScalar(k).add(c); pos.setXYZ(i, v.x, v.y, v.z) } }
    geo.computeVertexNormals()
    g.add(new THREE.Mesh(geo, horns))
    for (const u of [0.15, 0.3, 0.45]) { const c = curve.getPoint(u); const tng = curve.getTangent(u); const ring = new THREE.Mesh(new THREE.TorusGeometry(0.115 * (1 - u * 0.85), 0.018, 8, 24), bone); ring.position.copy(c); ring.lookAt(c.clone().add(tng)); g.add(ring) }
  }
  return g
}

// The Iron Skull (the Dungeons' prize): no cup. A skull in the dungeon guard's iron helm on an
// iron-banded stone column, a battered shield and two crossed spears behind it, chains slung from
// the column to the plinth's corners.
function ironSkullTrophy(look) {
  const g = new THREE.Group()
  const iron = new THREE.MeshStandardMaterial({ color: look.metal, metalness: 1, roughness: look.rough ?? 0.4 })
  const stone = new THREE.MeshStandardMaterial({ color: 0x4a443c, metalness: 0, roughness: 0.9 })
  const stoneDark = new THREE.MeshStandardMaterial({ color: 0x2e2a25, metalness: 0, roughness: 0.95 })
  const gem = new THREE.MeshStandardMaterial({ color: look.gem, emissive: look.gem, emissiveIntensity: look.gemGlow ?? 1.6, metalness: 0.2, roughness: 0.1 })
  const bone = new THREE.MeshStandardMaterial({ color: look.bone ?? 0x8f8572, metalness: 0.05, roughness: 0.55 })
  const dark = new THREE.MeshStandardMaterial({ color: 0x0a0605, roughness: 0.9 })
  const wood = new THREE.MeshStandardMaterial({ color: 0x3a2616, roughness: 0.8 })
  const red = new THREE.MeshStandardMaterial({ color: 0x6a1414, roughness: 0.7 })
  // stepped stone plinth, iron corner caps with rivets
  const p1 = new THREE.Mesh(new RoundedBoxGeometry(1.7, 0.36, 1.7, 3, 0.05), stoneDark); p1.position.y = 0.18; g.add(p1)
  const p2 = new THREE.Mesh(new RoundedBoxGeometry(1.3, 0.3, 1.3, 3, 0.05), stone); p2.position.y = 0.51; g.add(p2)
  for (const [x, z] of [[-0.78, -0.78], [0.78, -0.78], [-0.78, 0.78], [0.78, 0.78]]) {
    const c = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.4, 0.24), iron); c.position.set(x, 0.2, z); g.add(c)
    const r = new THREE.Mesh(new THREE.SphereGeometry(0.04, 10, 8), iron); r.position.set(x, 0.42, z); g.add(r)
  }
  // crossed bones on the front of the plinth
  for (const s of [-1, 1]) {
    const b = new THREE.Group()
    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.6, 12), bone); shaft.rotation.z = Math.PI / 2; b.add(shaft)
    for (const e of [-1, 1]) for (const k of [-1, 1]) { const kn = new THREE.Mesh(new THREE.SphereGeometry(0.05, 12, 8), bone); kn.position.set(e * 0.31, k * 0.035, 0); b.add(kn) }
    b.position.set(0, 0.2, 0.87); b.rotation.z = s * 0.4; g.add(b)
  }
  // the column: octagonal stone, three riveted iron bands, a capital
  const col = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.36, 1.5, 8), stone); col.position.y = 1.41; g.add(col)
  for (const y of [0.85, 1.4, 1.95]) {
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.39, 0.39, 0.1, 8), iron); band.position.y = y; g.add(band)
    for (let k = 0; k < 8; k++) { const a = k / 8 * TAU + TAU / 16; const r = new THREE.Mesh(new THREE.SphereGeometry(0.03, 8, 6), iron); r.position.set(Math.cos(a) * 0.4, y, Math.sin(a) * 0.4); g.add(r) }
  }
  const cap = new THREE.Mesh(new RoundedBoxGeometry(0.9, 0.2, 0.9, 3, 0.04), stone); cap.position.y = 2.25; g.add(cap)
  // shield and crossed spears behind the skull
  const sh = new THREE.Shape(); sh.moveTo(-0.55, 0.5); sh.lineTo(0.55, 0.5); sh.lineTo(0.55, 0.05); sh.quadraticCurveTo(0.5, -0.45, 0, -0.75); sh.quadraticCurveTo(-0.5, -0.45, -0.55, 0.05); sh.lineTo(-0.55, 0.5)
  const shieldMat = new THREE.MeshStandardMaterial({ color: 0x3a3d44, metalness: 0.6, roughness: 0.7 })
  const shield = extrude(sh, 0.08, shieldMat, 0.03); shield.position.set(0, 2.95, -0.42); g.add(shield)
  const boss = new THREE.Mesh(new THREE.SphereGeometry(0.12, 16, 10), iron); boss.position.set(0, 2.6, -0.33); g.add(boss)
  const stripe = new THREE.Mesh(new THREE.BoxGeometry(0.22, 1.1, 0.03), red); stripe.position.set(0, 2.85, -0.35); g.add(stripe)
  for (const s of [-1, 1]) {
    const sp = new THREE.Group()
    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 2.4, 10), wood); sp.add(shaft)
    const head = new THREE.Mesh(new THREE.ConeGeometry(0.08, 0.34, 4), iron); head.position.y = 1.36; sp.add(head)
    sp.position.set(0, 2.9, -0.52); sp.rotation.z = s * 0.62; g.add(sp)
  }
  // the skull in the guard's helm (dome, rim, nasal, red crest)
  const top = new THREE.Group()
  const sk = skullTop(bone, gem, dark, null); top.add(sk)
  const helm = new THREE.MeshStandardMaterial({ color: 0x3e4249, metalness: 0.85, roughness: 0.55 })
  const dome = new THREE.Mesh(new THREE.SphereGeometry(0.38, 32, 16, 0, TAU, 0, Math.PI / 2), helm); dome.scale.set(1, 0.95, 1.1); dome.position.y = 0.15; top.add(dome)
  const rim = new THREE.Mesh(new THREE.TorusGeometry(0.38, 0.035, 10, 40), helm); rim.rotation.x = Math.PI / 2; rim.scale.set(1, 1.1, 1); rim.position.y = 0.15; top.add(rim)
  const nasal = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.3, 0.05), helm); nasal.position.set(0, 0.02, 0.4); top.add(nasal)
  const crest = new THREE.Mesh(new RoundedBoxGeometry(0.1, 0.28, 0.7, 2, 0.04), red); crest.position.set(0, 0.55, -0.02); top.add(crest)
  top.scale.setScalar(1.5)
  g.add(top)
  // chains from the column's top band down to the plinth corners, sagging
  for (const [x, z] of [[-0.78, 0.78], [0.78, 0.78], [-0.78, -0.78], [0.78, -0.78]]) {
    const a = V(x * 0.5, 1.95, z * 0.5), b = V(x, 0.42, z)
    for (let k = 0; k <= 9; k++) {
      const u = k / 9; const p = a.clone().lerp(b, u); p.x += x * 0.12 * Math.sin(u * Math.PI); p.z += z * 0.12 * Math.sin(u * Math.PI)
      const l = new THREE.Mesh(new THREE.TorusGeometry(0.045, 0.014, 8, 14), iron); l.position.copy(p); l.rotation.set(k % 2 ? Math.PI / 2 : 0, Math.atan2(x, z), 0); g.add(l)
    }
  }
  g.userData = { top, cup: col, gem, metal: iron, topY: 2.75 }
  return g
}

// The Abyss Trophy (the Endless Depths' floor 50): no cup. A stair of stone treads winding up round
// a dark column out of a broken plinth, and on top the lantern that found its way down: an iron
// cage round a violet flame, chains slung from it to the plinth's corners.
function abyssTrophy(look) {
  const g = new THREE.Group()
  const iron = new THREE.MeshStandardMaterial({ color: look.metal, metalness: 1, roughness: look.rough ?? 0.35 })
  const stone = new THREE.MeshStandardMaterial({ color: 0x55506a, metalness: 0, roughness: 0.9 })
  const stoneDark = new THREE.MeshStandardMaterial({ color: 0x272338, metalness: 0, roughness: 0.95 })
  const gem = new THREE.MeshStandardMaterial({ color: look.gem, emissive: look.gem, emissiveIntensity: look.gemGlow ?? 2, metalness: 0.1, roughness: 0.2 })
  const crystal = new THREE.MeshStandardMaterial({ color: look.gem, emissive: look.gem, emissiveIntensity: 0.7, metalness: 0.1, roughness: 0.15, flatShading: true })
  // plinth: two octagonal stones, iron bands round them, studded
  const p1 = new THREE.Mesh(new THREE.CylinderGeometry(1.02, 1.1, 0.34, 8), stoneDark); p1.position.y = 0.17; p1.rotation.y = TAU / 16; g.add(p1)
  const b1 = new THREE.Mesh(new THREE.CylinderGeometry(1.09, 1.09, 0.08, 8), iron); b1.position.y = 0.2; b1.rotation.y = TAU / 16; g.add(b1)
  const p2 = new THREE.Mesh(new THREE.CylinderGeometry(0.84, 0.9, 0.22, 8), stone); p2.position.y = 0.45; p2.rotation.y = TAU / 16; g.add(p2)
  for (let k = 0; k < 8; k++) { const a = k / 8 * TAU; const r = new THREE.Mesh(new THREE.OctahedronGeometry(0.06), k % 2 ? iron : gem); r.position.set(Math.cos(a + TAU / 4) * 1.03, 0.2, Math.sin(a + TAU / 4) * 1.03); g.add(r) }
  // the column and its bands
  const col = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.32, 1.9, 12), stoneDark); col.position.y = 1.5; g.add(col)
  for (const y of [0.62, 2.36]) { const b = new THREE.Mesh(new THREE.TorusGeometry(y < 1 ? 0.33 : 0.27, 0.045, 10, 32), iron); b.rotation.x = Math.PI / 2; b.position.y = y; g.add(b) }
  // the stair: treads winding up round it, an iron post and a rail along their outer edge
  const N = 22, rail = []
  for (let i = 0; i < N; i++) {
    const u = i / (N - 1), a = 1.1 + u * TAU * 1.6, y = 0.62 + u * 1.6, r = 0.74 - u * 0.22
    const st = new THREE.Group(); st.rotation.y = -a; st.position.y = y
    const t = new THREE.Mesh(new RoundedBoxGeometry(r - 0.18, 0.085, 0.27 - u * 0.05, 2, 0.02), i % 2 ? stone : new THREE.MeshStandardMaterial({ color: 0x645e7c, roughness: 0.9 })); t.position.x = 0.18 + (r - 0.18) / 2; st.add(t)
    if (i % 3 === 0) { const e = new THREE.Mesh(new THREE.BoxGeometry(r - 0.3, 0.018, 0.02), gem); e.position.set(0.2 + (r - 0.18) / 2, 0.045, 0.12 - u * 0.025); st.add(e) }
    if (i % 2 === 0) { const po = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.014, 0.26, 8), iron); po.position.set(r - 0.04, 0.16, 0); st.add(po) }
    g.add(st)
    rail.push(V(Math.cos(a) * (r - 0.04), y + 0.29, Math.sin(a) * (r - 0.04)))
  }
  g.add(new THREE.Mesh(new THREE.TubeGeometry(new THREE.CatmullRomCurve3(rail), 90, 0.02, 8, false), iron))
  // crystals broken up through the plinth
  for (const [a, h, d] of [[0.6, 0.5, 0.86], [0.95, 0.32, 0.92], [2.5, 0.44, 0.86], [2.2, 0.28, 0.94], [4.1, 0.46, 0.84], [5.4, 0.36, 0.88]]) { const c = new THREE.Mesh(new THREE.CylinderGeometry(0, 0.09, h, 5), crystal); c.position.set(Math.cos(a) * d, 0.34 + h / 2, Math.sin(a) * d); c.rotation.set(Math.sin(a) * 0.3, a, -Math.cos(a) * 0.3); g.add(c) }
  // the lantern
  const top = new THREE.Group()
  const base = lathe([[0, -0.42], [0.3, -0.42], [0.36, -0.36], [0.33, -0.28], [0.24, -0.25], [0, -0.25]], iron, 6); top.add(base)
  const roof = lathe([[0, 0.72], [0.05, 0.66], [0.1, 0.56], [0.3, 0.42], [0.42, 0.36], [0.38, 0.32], [0, 0.32]], iron, 6); top.add(roof)
  for (let k = 0; k < 6; k++) { const a = k / 6 * TAU; const b = new THREE.Mesh(new THREE.CylinderGeometry(0.022, 0.022, 0.6, 8), iron); b.position.set(Math.cos(a) * 0.29, 0.04, Math.sin(a) * 0.29); top.add(b) }
  for (const y of [-0.1, 0.18]) { const r = new THREE.Mesh(new THREE.TorusGeometry(0.29, 0.014, 6, 6), iron); r.rotation.x = Math.PI / 2; r.position.y = y; top.add(r) }
  const ringT = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.025, 10, 28), iron); ringT.position.y = 0.82; top.add(ringT)
  const fl = extrude(flameShape(), 0.14, gem, 0.05); fl.scale.setScalar(0.42); fl.position.y = 0.0; top.add(fl)
  const fl2 = fl.clone(); fl2.rotation.y = Math.PI / 2; top.add(fl2)
  top.scale.setScalar(1.15); g.add(top)
  // chains from the lantern's foot to the plinth
  for (const [x, z] of [[-0.72, 0.62], [0.72, 0.62], [-0.72, -0.62], [0.72, -0.62]]) {
    const a = V(x * 0.42, 2.52, z * 0.42), b = V(x * 1.1, 0.4, z * 1.1)
    for (let k = 0; k <= 15; k++) { const u = k / 15; const p = a.clone().lerp(b, u); const q = 0.16 * Math.sin(u * Math.PI); p.x += Math.sign(x) * q; p.z += Math.sign(z) * q; const l = new THREE.Mesh(new THREE.TorusGeometry(0.055, 0.016, 8, 14), iron); l.scale.y = 1.35; l.position.copy(p); l.rotation.set(0, Math.atan2(x, z) + (k % 2 ? Math.PI / 2 : 0), 0); g.add(l) }
  }
  g.userData = { top, cup: col, gem, metal: iron, topY: 3.02 }
  return g
}

// The Endless Trophy (floor 100): the endless sign itself, a great loop of gold standing on its
// crossing, a black sun held where its arms meet; under it a round stair going down ring by ring
// into a lit pit, and the run's three lantern flames burning round its foot.
function endlessTrophy(look) {
  const g = new THREE.Group()
  const gold = new THREE.MeshStandardMaterial({ color: 0xe09a26, metalness: 1, roughness: look.rough ?? 0.2, envMapIntensity: 0.7 })
  const night = new THREE.MeshStandardMaterial({ color: look.enamel, metalness: 0.4, roughness: 0.4 })
  const night2 = new THREE.MeshStandardMaterial({ color: 0x1c2550, metalness: 0.35, roughness: 0.45 })
  const gem = new THREE.MeshStandardMaterial({ color: look.gem, emissive: look.gem, emissiveIntensity: look.gemGlow ?? 1.8, metalness: 0.1, roughness: 0.2 })
  const cold = new THREE.MeshStandardMaterial({ color: 0x6fd8ff, emissive: 0x2a90e0, emissiveIntensity: 0.55, roughness: 0.3 })
  // the foot: a broad ring, and rings stepping up to a pedestal
  for (const [r, y, h, m] of [[1.12, 0.12, 0.24, night], [0.94, 0.34, 0.2, night2], [0.76, 0.53, 0.18, night], [0.58, 0.71, 0.18, night2]]) {
    const c = new THREE.Mesh(new THREE.CylinderGeometry(r, r + 0.03, h, 64), m); c.position.y = y; g.add(c)
    const e = new THREE.Mesh(new THREE.TorusGeometry(r + 0.004, 0.028, 10, 80), gold); e.rotation.x = Math.PI / 2; e.position.y = y + h / 2; g.add(e)
    // little treads climbing it, front and back
    for (const f of [1, -1]) for (let k = -1; k <= 1; k++) { const t = new THREE.Mesh(new RoundedBoxGeometry(0.13, 0.05, 0.09, 2, 0.012), gold); const a = f * Math.PI / 2 + k * (0.17 / r); t.position.set(Math.cos(a) * (r + 0.05), y - h * 0.18, Math.sin(a) * (r + 0.05)); t.rotation.y = -a + Math.PI / 2; g.add(t) }
  }
  for (let k = 0; k < 24; k++) { const a = k / 24 * TAU; if (Math.abs(Math.cos(a)) < 0.2) continue; const r = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.09, 0.02), k % 2 ? cold : gem); r.position.set(Math.cos(a) * 1.145, 0.12, Math.sin(a) * 1.145); r.rotation.y = -a + Math.PI / 2; g.add(r) }
  // the pedestal: a waisted gold stem with a cold ring round it
  g.add(lathe([[0, 0.8], [0.44, 0.8], [0.42, 0.88], [0.2, 0.98], [0.13, 1.14], [0.11, 1.3], [0.2, 1.42], [0.3, 1.47], [0.32, 1.54], [0, 1.58]], gold))
  const kn = new THREE.Mesh(new THREE.TorusGeometry(0.15, 0.04, 12, 48), cold); kn.rotation.x = Math.PI / 2; kn.position.y = 1.2; g.add(kn)
  // three lantern flames round the foot
  for (let k = 0; k < 3; k++) {
    const a = Math.PI / 2 + k * TAU / 3 + TAU / 6, x = Math.cos(a) * 0.94, z = Math.sin(a) * 0.94
    const cup = lathe([[0, 0], [0.13, 0], [0.1, 0.05], [0.05, 0.1], [0.06, 0.16], [0.13, 0.24], [0.15, 0.3], [0, 0.26]], gold, 24); cup.position.set(x, 0.24, z); g.add(cup)
    const f = extrude(flameShape(), 0.1, gem, 0.04); f.scale.setScalar(0.3); f.position.set(x, 0.64, z); g.add(f)
  }
  // the loop, standing on its crossing, a line of cold light running inside it
  const top = new THREE.Group()
  const at = (t, s, dz) => { const d = 1 + Math.sin(t) ** 2; return V(1.18 * s * Math.cos(t) / d, 1.18 * s * 1.05 * Math.sin(t) * Math.cos(t) / d, dz - Math.sin(t) * 0.12) }
  const curve = (s, dz) => new THREE.CatmullRomCurve3(Array.from({ length: 80 }, (_, i) => at(i / 80 * TAU, s, dz)), true)
  top.add(new THREE.Mesh(new THREE.TubeGeometry(curve(1, 0), 200, 0.105, 18, true), gold))
  for (const dz of [0.1, -0.1]) top.add(new THREE.Mesh(new THREE.TubeGeometry(curve(1, dz), 200, 0.016, 8, true), cold))
  // the black sun in the crossing, its rim burning
  const sun = new THREE.Mesh(new THREE.SphereGeometry(0.21, 40, 24), new THREE.MeshStandardMaterial({ color: 0x020206, roughness: 0.25, metalness: 0.2 })); top.add(sun)
  const halo = new THREE.Mesh(new THREE.TorusGeometry(0.3, 0.02, 10, 64), gem); halo.rotation.x = 1.25; top.add(halo)
  const halo2 = new THREE.Mesh(new THREE.TorusGeometry(0.25, 0.016, 10, 64), gem); top.add(halo2)
  // gold stem-top fingers holding it
  for (let k = 0; k < 4; k++) { const a = k / 4 * TAU + TAU / 8; const c = new THREE.CatmullRomCurve3([V(Math.cos(a) * 0.2, 1.52, Math.sin(a) * 0.2), V(Math.cos(a) * 0.34, 1.85, Math.sin(a) * 0.3), V(Math.cos(a) * 0.3, 2.2, Math.sin(a) * 0.26), V(Math.cos(a) * 0.2, 2.42, Math.sin(a) * 0.18)]); g.add(new THREE.Mesh(new THREE.TubeGeometry(c, 24, 0.035, 10, false), gold)) }
  top.scale.setScalar(1.12); g.add(top)
  g.userData = { top, cup: null, gem, metal: gold, topY: 2.62 }
  return g
}

// Builds one trophy. look: { metal, enamel, gem, topper, glass? }
export function makeTrophy(look) {
  if (look.form === 'ironskull') return ironSkullTrophy(look)
  if (look.form === 'abyss') return abyssTrophy(look)
  if (look.form === 'endless') return endlessTrophy(look)
  const g = new THREE.Group()
  const metal = new THREE.MeshStandardMaterial({ color: look.metal, metalness: 1, roughness: look.rough ?? 0.22 })
  const enamel = new THREE.MeshStandardMaterial({ color: look.enamel, metalness: 0.3, roughness: 0.35, emissive: look.enamelGlow ?? 0x000000, emissiveIntensity: 0.6 })
  const gem = new THREE.MeshStandardMaterial({ color: look.gem, emissive: look.gem, emissiveIntensity: look.gemGlow ?? 1.6, metalness: 0.2, roughness: 0.1 })
  const body = look.glass ? new THREE.MeshPhysicalMaterial({ color: look.glass, metalness: 0, roughness: 0.05, transmission: 0.0, transparent: true, opacity: 0.92, emissive: look.glass, emissiveIntensity: 0.25, clearcoat: 1 }) : metal
  // plinth: dark block, trim, nameplate
  const plinth = new THREE.Mesh(new RoundedBoxGeometry(1.5, 0.42, 1.5, 4, 0.06), enamel); plinth.position.y = 0.21; g.add(plinth)
  const trim = new THREE.Mesh(new RoundedBoxGeometry(1.58, 0.08, 1.58, 3, 0.03), metal); trim.position.y = 0.44; g.add(trim)
  const trim2 = trim.clone(); trim2.position.y = 0.02; g.add(trim2)
  const plate = new THREE.Mesh(new RoundedBoxGeometry(0.8, 0.18, 0.04, 2, 0.02), metal); plate.position.set(0, 0.22, 0.76); g.add(plate)
  for (const sx of [-0.6, 0.6]) { const s = new THREE.Mesh(new THREE.OctahedronGeometry(0.07), gem); s.position.set(sx, 0.22, 0.77); g.add(s) }
  const step = new THREE.Mesh(new RoundedBoxGeometry(1.1, 0.16, 1.1, 3, 0.04), metal); step.position.y = 0.55; g.add(step)
  // stem + cup (lathe)
  g.add(lathe([[0, 0.62], [0.42, 0.62], [0.4, 0.7], [0.18, 0.78], [0.12, 0.95], [0.1, 1.15], [0.16, 1.22], [0.1, 1.3], [0.12, 1.42], [0.0, 1.42]], metal))
  const knot = new THREE.Mesh(new THREE.TorusGeometry(0.15, 0.05, 16, 48), gem); knot.rotation.x = Math.PI / 2; knot.position.y = 1.22; g.add(knot)
  const cupPts = [[0.0, 1.4], [0.22, 1.42], [0.42, 1.55], [0.6, 1.8], [0.68, 2.1], [0.7, 2.35], [0.74, 2.42], [0.7, 2.45], [0.64, 2.38], [0.62, 2.1], [0.55, 1.85], [0.0, 1.62]]
  const cup = lathe(cupPts, body); g.add(cup)
  const lip = new THREE.Mesh(new THREE.TorusGeometry(0.72, 0.045, 16, 96), metal); lip.rotation.x = Math.PI / 2; lip.position.y = 2.43; g.add(lip)
  const band = new THREE.Mesh(new THREE.TorusGeometry(0.63, 0.04, 12, 96), metal); band.rotation.x = Math.PI / 2; band.position.y = 1.82; g.add(band)
  // emblem gem on the cup front
  const em = new THREE.Mesh(new THREE.OctahedronGeometry(0.15), gem); em.scale.set(1, 1.3, 0.5); em.position.set(0, 2.08, 0.68); g.add(em)
  const emR = new THREE.Mesh(new THREE.TorusGeometry(0.2, 0.03, 12, 48), metal); emR.position.set(0, 2.08, 0.66); g.add(emR)
  // handles
  for (const s of [-1, 1]) {
    const h = new THREE.Mesh(new THREE.TorusGeometry(0.32, 0.055, 16, 48, Math.PI * 1.25), metal)
    h.position.set(s * 0.7, 2.05, 0); h.rotation.z = s > 0 ? -Math.PI * 0.62 : Math.PI * 0.37; g.add(h)
    const ball = new THREE.Mesh(new THREE.SphereGeometry(0.07, 20, 12), gem); ball.position.set(s * 1.0, 2.2, 0); g.add(ball)
  }
  // topper floating over the cup
  let top
  if (look.topper === 'flame') top = extrude(flameShape(), 0.12, gem, 0.03)
  else if (look.topper === 'bolt') top = extrude(boltShape(), 0.12, gem, 0.03)
  else if (look.topper === 'star') top = extrude(starShape(5, 0.42, 0.18), 0.14, gem, 0.04)
  else if (look.topper === 'flake') top = snowflakeTop(gem)
  else if (look.topper === 'town') top = townTop(metal, gem)
  else if (look.topper === 'flag') top = flagTop(metal, gem)
  else if (look.topper === 'skull' || look.topper === 'hellskull') {
    const bone = new THREE.MeshStandardMaterial({ color: look.bone ?? 0xe8dfc8, metalness: 0.05, roughness: 0.55 })
    const dark = new THREE.MeshStandardMaterial({ color: 0x0a0605, roughness: 0.9 })
    const horn = look.topper === 'hellskull' ? new THREE.MeshStandardMaterial({ color: 0x1a0d0a, metalness: 0.4, roughness: 0.35, emissive: 0x3a0800, emissiveIntensity: 0.5 }) : null
    top = skullTop(bone, gem, dark, horn)
  }
  else top = hornCrown(metal, gem)
  top.position.y = look.topper === 'crown' ? 2.6 : look.topper === 'town' ? 2.42 : look.topper === 'flag' ? 2.78 : 3.0
  if (look.topper === 'town') g.userData.topY = 2.42
  if (look.topper === 'flag') g.userData.topY = 2.78
  top.scale.setScalar(look.topper === 'town' ? 0.84 : look.topper === 'flag' ? 1.15 : look.topper === 'crown' ? 1.45 : look.topper === 'skull' ? 1.25 : look.topper === 'hellskull' ? 1.05 : 0.95)
  g.add(top)
  // per-element extras so each silhouette differs
  if (look.topper === 'flake') {
    for (let i = 0; i < 9; i++) { const a = i / 9 * TAU + 0.3; const h = 0.35 + hash(i + 2) * 0.55; const c = new THREE.Mesh(new THREE.CylinderGeometry(0, 0.09 + hash(i) * 0.05, h, 6), body); const r = 0.66; c.position.set(Math.cos(a) * r, 0.62 + h / 2 - 0.05, Math.sin(a) * r); c.rotation.set(Math.sin(a) * 0.35, 0, -Math.cos(a) * 0.35); g.add(c) }
  } else if (look.topper === 'bolt') {
    for (const s of [-1, 1]) { const w = new THREE.Shape(); w.moveTo(0, 0); w.quadraticCurveTo(0.35, 0.25, 0.75, 0.55); w.lineTo(0.55, 0.32); w.lineTo(0.7, 0.3); w.lineTo(0.45, 0.12); w.lineTo(0.55, 0.06); w.quadraticCurveTo(0.25, -0.05, 0, -0.12); const m = extrude(w, 0.05, metal, 0.02); m.position.set(s * 0.95, 1.95, 0); m.scale.x = s; g.add(m) }
  } else if (look.topper === 'star') {
    for (let i = 0; i < 5; i++) { const a = i / 5 * TAU; const st = extrude(starShape(5, 0.09, 0.04), 0.03, gem, 0.01); st.position.set(Math.cos(a) * 0.58, 1.05 + (i % 2) * 0.1, Math.sin(a) * 0.58); g.add(st) }
  } else if (look.topper === 'flag') {
    // two little crossed chequered flags on the plinth's front, stars on the step's corners
    for (const sx of [-1, 1]) {
      const f = new THREE.Group()
      const st = new THREE.Mesh(new THREE.CylinderGeometry(0.012, 0.012, 0.3, 8), metal); st.position.y = 0; f.add(st)
      const cl = new THREE.Mesh(new THREE.PlaneGeometry(0.17, 0.11), new THREE.MeshStandardMaterial({ map: chequer(4, 3), roughness: 0.55 })); cl.position.set(sx * -0.085, 0.09, 0.002); f.add(cl)
      f.position.set(sx * 0.07, 0.24, 0.79); f.rotation.z = sx * 0.5; g.add(f)
    }
    for (const [x, z] of [[-0.48, -0.48], [0.48, -0.48], [-0.48, 0.48], [0.48, 0.48]]) { const st = extrude(starShape(5, 0.1, 0.045), 0.04, gem, 0.012); st.position.set(x, 0.78, z); g.add(st) }
    plate.visible = false
  } else if (look.topper === 'town') {
    // gold stars on the step's corners and a star on the plinth's front
    for (const [x, z] of [[-0.48, -0.48], [0.48, -0.48], [-0.48, 0.48], [0.48, 0.48]]) { const st = extrude(starShape(5, 0.11, 0.05), 0.04, metal, 0.012); st.position.set(x, 0.78, z); g.add(st) }
    const em2 = extrude(starShape(5, 0.13, 0.06), 0.04, gem, 0.012); em2.position.set(0, 0.22, 0.8); g.add(em2); plate.visible = false
  } else if (look.topper === 'crown') {
    for (const [x, z] of [[-0.68, -0.68], [0.68, -0.68], [-0.68, 0.68], [0.68, 0.68]]) { const sp = new THREE.Mesh(new THREE.ConeGeometry(0.08, 0.5, 6), metal); sp.position.set(x, 0.7, z); g.add(sp); const o = new THREE.Mesh(new THREE.SphereGeometry(0.06, 16, 8), gem); o.position.set(x, 0.98, z); g.add(o) }
  } else if (look.topper === 'skull' || look.topper === 'hellskull') {
    const bone = new THREE.MeshStandardMaterial({ color: look.bone ?? 0xe8dfc8, metalness: 0.05, roughness: 0.55 })
    // a burning emblem on the plinth front, iron spikes on the step's corners
    const emb = extrude(flameShape(), 0.05, gem, 0.02); emb.scale.setScalar(0.34); emb.position.set(0, 0.22, 0.8); g.add(emb)
    for (const s of look.topper === 'skull' ? [-1, 1] : []) {
      const b = new THREE.Group()
      const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.62, 12), bone); shaft.rotation.z = Math.PI / 2; b.add(shaft)
      for (const e of [-1, 1]) for (const k of [-1, 1]) { const kn = new THREE.Mesh(new THREE.SphereGeometry(0.05, 12, 8), bone); kn.position.set(e * 0.32, k * 0.035, 0); b.add(kn) }
      b.position.set(0, 0.22, 0.8); b.rotation.z = s * 0.42; g.add(b)
    }
    for (const [x, z] of [[-0.48, -0.48], [0.48, -0.48], [-0.48, 0.48], [0.48, 0.48]]) { const sp = new THREE.Mesh(new THREE.ConeGeometry(0.06, 0.34, 8), metal); sp.position.set(x, 0.8, z); g.add(sp) }
    if (look.topper === 'skull') {
      // chains hanging off the handles
      for (const s of [-1, 1]) for (let k = 0; k < 6; k++) { const l = new THREE.Mesh(new THREE.TorusGeometry(0.05, 0.016, 8, 16), metal); l.position.set(s * 1.0, 2.1 - k * 0.085, 0); l.rotation.y = k % 2 ? Math.PI / 2 : 0; g.add(l) }
    } else {
      for (const s of [-1, 1]) { const fl = extrude(flameShape(), 0.06, gem, 0.02); fl.scale.setScalar(0.7); fl.position.set(s * 0.78, 0.78, 0.4); g.add(fl) }
    }
    plate.visible = false
  } else {
    for (const s of [-1, 1]) { const fl = extrude(flameShape(), 0.06, gem, 0.02); fl.scale.setScalar(0.55); fl.position.set(s * 0.78, 0.72, 0.4); g.add(fl) }
  }
  g.userData = { top, cup, gem, metal, topY: g.userData.topY }
  return g
}

// ── effects: f(t) updates a trophy's effect objects at time t (0..L, loops) ──
export const LOOKS = {
  inferno: { name: 'INFERNO CUP', event: 'Inferno Rush week', metal: 0xffc23a, enamel: 0x3a0a06, enamelGlow: 0x220000, gem: 0xff5a10, topper: 'flame', glow: 0xff6a1a },
  frost: { name: 'FROSTBITE', event: 'Frostbite Frenzy week', metal: 0xa8d8ff, enamel: 0x0f3150, gem: 0x5fd0ff, glass: 0x4aa8e0, topper: 'flake', glow: 0x7fd8ff, rough: 0.12 },
  storm: { name: 'STORMCALLER', event: 'Storm Surge week', metal: 0xc9d6ff, enamel: 0x101a46, gem: 0x56b8ff, topper: 'bolt', glow: 0x4aa8ff, rough: 0.15 },
  cosmic: { name: 'STARFALL', event: 'Starfall Fortune week', metal: 0xffd77a, enamel: 0x1d0a3e, gem: 0xd77bff, glass: 0x5a2aa8, topper: 'star', glow: 0xb56bff },
  ironskull: { name: 'IRON SKULL', event: 'The Catacombs', metal: 0x7d838c, enamel: 0x2b2724, gem: 0xffa040, topper: 'skull', form: 'ironskull', glow: 0xffb060, rough: 0.42, gemGlow: 2.2, bone: 0x8f8572 },
  hellfire: { name: 'HELLFIRE', event: 'The Catacombs', metal: 0x3a1410, enamel: 0x1a0503, enamelGlow: 0x300400, gem: 0xff4a10, topper: 'hellskull', glow: 0xff5a1f, rough: 0.3, gemGlow: 2.6, bone: 0x7a6a58, glass: 0x6a1206 },
  abyss: { name: 'ABYSS TROPHY', event: 'The Endless Depths', metal: 0x8a84a8, enamel: 0x160a2c, gem: 0x9a5bff, topper: 'lantern', form: 'abyss', glow: 0xa878ff, rough: 0.34, gemGlow: 2.2 },
  endless: { name: 'ENDLESS TROPHY', event: 'The Endless Depths', metal: 0xffbe3c, enamel: 0x0b1024, gem: 0xff9a2a, topper: 'loop', form: 'endless', glow: 0x9a6420, rough: 0.42, gemGlow: 0.9 },
  toptown: { name: 'TOP TOWN', event: 'Top Towns #1', metal: 0xe8a820, enamel: 0x0a1440, enamelGlow: 0x000000, gem: 0xffb43a, topper: 'town', glow: 0x2f5bff, rough: 0.32, gemGlow: 1.3 },
  void: { name: 'VOID CROWN', event: 'Monthly Championship', metal: 0x4a3a66, enamel: 0x0b0710, gem: 0xb026ff, glass: 0x1a1024, topper: 'crown', glow: 0x9a2cff, rough: 0.3, gemGlow: 2.4 },
  // The campaign's seven chapter trophies (shared/RaceUnlocks): one cup, the chapter's colour in its
  // gems, a chequered flag on top; bronze, silver or gold by the chapter's stars.
  chapter1: { name: 'BACK STREETS', event: 'Campaign chapter 1', metal: 0xffc23a, enamel: 0x1b1430, gem: 0xff7a1a, topper: 'flag', glow: 0xff9a3a, gemGlow: 1.2 },
  chapter2: { name: 'HARBOR RUN', event: 'Campaign chapter 2', metal: 0xffc23a, enamel: 0x1b1430, gem: 0x2f9bff, topper: 'flag', glow: 0x4aa8ff, gemGlow: 1.2 },
  chapter3: { name: 'DESERT STRIP', event: 'Campaign chapter 3', metal: 0xffc23a, enamel: 0x1b1430, gem: 0xffb020, topper: 'flag', glow: 0xffc040, gemGlow: 1.2 },
  chapter4: { name: 'MOUNTAIN PASS', event: 'Campaign chapter 4', metal: 0xffc23a, enamel: 0x1b1430, gem: 0x9fe8ff, topper: 'flag', glow: 0xa8e8ff, gemGlow: 1.2 },
  chapter5: { name: 'SUNSET BOARDWALK', event: 'Campaign chapter 5', metal: 0xffc23a, enamel: 0x1b1430, gem: 0xff4fa0, topper: 'flag', glow: 0xff6ab0, gemGlow: 1.2 },
  chapter6: { name: 'HARVEST BACKROADS', event: 'Campaign chapter 6', metal: 0xffc23a, enamel: 0x1b1430, gem: 0x7ad13a, topper: 'flag', glow: 0x9ae05a, gemGlow: 1.2 },
  chapter7: { name: 'CHAMPIONS SPEEDWAY', event: 'Campaign chapter 7', metal: 0xffc23a, enamel: 0x1b1430, gem: 0xb04dff, topper: 'flag', glow: 0xc070ff, gemGlow: 1.2 },
}

export function addEffects(trophy, kind, tier = 4) {
  const fx = new THREE.Group(); trophy.add(fx)
  const up = (n) => Math.round(n * [0, 0.15, 0.35, 0.65, 1][tier])
  const look = LOOKS[kind]
  const halo = new Sprites(fx, T.glow, 1); const ring = new Sprites(fx, T.ring, 2)
  const { top } = trophy.userData
  const parts = []
  const P = (map, n, bl) => { const s = new Sprites(fx, map, n, bl); parts.push(s); return s }
  let f
  if (look.topper === 'flag') {
    // a winner's moment: twinkles round the cup, and for gold a slow fall of confetti in the
    // chapter's colour and gold
    const tw = P(T.star, up(16)), conf = P(T.confetti, tier >= 3 ? 14 : 0, THREE.NormalBlending)
    const CC = [look.gem, 0xffd24a, 0xffffff, look.gem, 0xfff0a0]
    f = (t) => {
      tw.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 40)) % 1; tw.set(i, V((hash(i + 41) - 0.5) * 2.4, 0.7 + hash(i + 42) * 3.2, (hash(i + 43) - 0.5) * 1.6), 0.2 * Math.sin(p * Math.PI), i % 3 ? look.glow : 0xffffff, Math.sin(p * Math.PI) * 0.75) })
      conf.list.forEach((_, i) => { const p = ((t / L) + hash(i)) % 1; const x = (hash(i + 1) - 0.5) * 3.0 + Math.sin(p * TAU * 2 + i) * 0.12; const z = (hash(i + 2) - 0.5) * 1.4; conf.set(i, V(x, 4.4 - p * 4.2, z), 0.13, CC[i % CC.length], Math.min(1, (1 - p) * 4) * Math.min(1, p * 8), p * TAU * 3 * (i % 2 ? 1 : -1) + hash(i) * 6) })
    }
  } else if (kind === 'inferno') {
    const fire = P(T.flame, up(70)), emb = P(T.star, up(40)), core = P(T.flame, up(16))
    f = (t) => {
      fire.list.forEach((_, i) => { const life = L / 3; const p = ((t / life) + hash(i)) % 1; const a = hash(i + 3) * TAU, r = 0.55 * (1 - p) * (0.6 + 0.4 * hash(i + 7)); const pos = V(Math.cos(a) * r + Math.sin(p * 9 + i) * 0.06, 2.4 + p * 1.6 * (0.7 + 0.5 * hash(i + 1)), Math.sin(a) * r); const c = new THREE.Color().lerpColors(new THREE.Color(0xfff0a0), new THREE.Color(0xff2a00), Math.min(1, p * 1.4)); fire.set(i, pos, 0.6 * (1 - p * 0.6), c, (1 - p) * 0.32 * Math.min(1, p * 8)) })
      core.list.forEach((_, i) => { const p = ((t / (L / 6)) + hash(i + 50)) % 1; core.set(i, V((hash(i) - 0.5) * 0.3, 2.95 + p * 0.5, 0.1), 0.5 * (1 - p), 0xffb040, (1 - p) * 0.3) })
      emb.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 20)) % 1; const a = hash(i + 30) * TAU + p * TAU; const r = 0.9 + 0.5 * hash(i); emb.set(i, V(Math.cos(a) * r, 0.4 + p * 3.6, Math.sin(a) * r), 0.16 * (1 - p) + 0.05, 0xffa040, (1 - p) * 1.2 * Math.min(1, p * 6)) })
    }
  } else if (kind === 'ironskull') {
    // dungeon: candle flames on the plinth corners, dust drifting through torchlight, eye flicker
    const cand = P(T.flame, up(4) * 6), dust = P(T.smoke, up(10)), mote = P(T.star, up(30))
    const C = [[-0.62, 0.62], [0.62, 0.62], [-0.62, -0.62], [0.62, -0.62]]
    f = (t) => {
      const nc = cand.list.length / 6
      for (let c = 0; c < nc; c++) for (let j = 0; j < 6; j++) { const p = ((t / (L / 4)) + j / 6 + hash(c)) % 1; const [x, z] = C[c]; cand.set(c * 6 + j, V(x + Math.sin(t * 9 + c) * 0.02, 0.58 + p * 0.22, z), 0.22 * (1 - p * 0.7), new THREE.Color().lerpColors(new THREE.Color(0xfff0b0), new THREE.Color(0xff6a10), p), (1 - p) * 0.5) }
      dust.list.forEach((_, i) => { const p = ((t / L) + hash(i)) % 1; const a = hash(i + 4) * TAU + p; dust.set(i, V(Math.cos(a) * (0.9 + p * 0.4), 0.3 + p * 1.2, Math.sin(a) * (0.9 + p * 0.4)), 1.0, 0xb8a890, Math.sin(p * Math.PI) * 0.1) })
      mote.list.forEach((_, i) => { const p = ((t / L) + hash(i + 70)) % 1; mote.set(i, V((hash(i + 71) - 0.5) * 2.6 + Math.sin(p * TAU + i) * 0.1, 0.5 + hash(i + 72) * 3.2 - p * 0.4, (hash(i + 73) - 0.5) * 2.6), 0.1, 0xffd090, Math.sin(p * Math.PI) * 0.9) })
      trophy.userData.gem.emissiveIntensity = (look.gemGlow ?? 1.6) * (0.75 + 0.25 * Math.sin((t / L) * TAU * 3) * Math.sin((t / L) * TAU * 5 + 1))
    }
  } else if (kind === 'hellfire') {
    // hellfire: the skull burns, a lava ring churns round the base, embers rise
    const fire = P(T.flame, up(80)), lava = P(T.glow, up(36)), emb = P(T.star, up(44)), smoke = P(T.smoke, up(8), THREE.NormalBlending)
    f = (t) => {
      fire.list.forEach((_, i) => { const p = ((t / (L / 3)) + hash(i)) % 1; const a = hash(i + 3) * TAU; const r = 0.45 * (1 - p) * (0.6 + 0.4 * hash(i + 7)); const pos = V(Math.cos(a) * r + Math.sin(p * 9 + i) * 0.07, 2.7 + p * 1.7 * (0.7 + 0.5 * hash(i + 1)), Math.sin(a) * r - 0.05); const c = new THREE.Color().lerpColors(new THREE.Color(0xffe080), new THREE.Color(0xc01000), Math.min(1, p * 1.3)); fire.set(i, pos, 0.62 * (1 - p * 0.6), c, (1 - p) * 0.34 * Math.min(1, p * 8)) })
      lava.list.forEach((_, i) => { const a = i / lava.list.length * TAU + (t / L) * TAU * 0.5; const w = 0.5 + 0.5 * Math.sin(a * 5 - (t / L) * TAU * 2); lava.set(i, V(Math.cos(a) * 1.05, 0.5, Math.sin(a) * 1.05), 0.3 + w * 0.15, w > 0.6 ? 0xffb040 : 0xff3a00, 0.35 + w * 0.4) })
      emb.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 20)) % 1; const a = hash(i + 30) * TAU + p * 3; const r = 0.8 + 0.6 * hash(i); emb.set(i, V(Math.cos(a) * r, 0.5 + p * 3.8, Math.sin(a) * r), 0.15 * (1 - p) + 0.05, i % 3 ? 0xff8030 : 0xffe0a0, (1 - p) * 1.2 * Math.min(1, p * 6)) })
      smoke.list.forEach((_, i) => { const p = ((t / L) + hash(i + 90)) % 1; smoke.set(i, V((hash(i) - 0.5) * 0.6, 4.0 + p * 0.8, -0.3), 1.2 + p, 0x1a0806, Math.sin(p * Math.PI) * 0.25) })
      trophy.userData.gem.emissiveIntensity = (look.gemGlow ?? 1.6) * (0.85 + 0.15 * Math.sin((t / L) * TAU * 4))
    }
  } else if (kind === 'abyss') {
    // the lantern's violet flame, spirits circling up the stair as ribbons of light, motes
    // rising out of the pit and cold mist pouring off the plinth
    const fire = P(T.flame, up(26)), mote = P(T.star, up(36)), mist = P(T.smoke, up(16))
    const ribs = Array.from({ length: Math.max(1, up(3)) }, () => new Ribbon(fx, 46))
    f = (t) => {
      fire.list.forEach((_, i) => { const p = ((t / (L / 3)) + hash(i)) % 1; const a = hash(i + 3) * TAU, r = 0.16 * (1 - p); fire.set(i, V(Math.cos(a) * r, 2.86 + p * 0.55, Math.sin(a) * r), 0.42 * (1 - p * 0.5), new THREE.Color().lerpColors(new THREE.Color(0xf0dcff), new THREE.Color(0x6a1fd8), Math.min(1, p * 1.4)), (1 - p) * 0.34 * Math.min(1, p * 8)) })
      ribs.forEach((rb, b) => {
        for (let i = 0; i < rb.n; i++) {
          const u = i / (rb.n - 1), h = ((t / L) + b / ribs.length + u * 0.3) % 1
          const a = 1.1 + h * TAU * 1.6 + b * 2.1
          const near = Math.min(1, h * 6) * Math.min(1, (1 - h) * 6)
          rb.set(i, V(Math.cos(a) * (1.05 - h * 0.3), 0.5 + h * 2.6, Math.sin(a) * (1.05 - h * 0.3)), 0.11 * Math.sin(u * Math.PI), i % 46 > 36 ? 0xffffff : 0x9a6bff, Math.sin(u * Math.PI) * 0.8 * near)
        }
        rb.update()
      })
      mote.list.forEach((_, i) => { const p = ((t / L) + hash(i + 20)) % 1; const a = hash(i + 30) * TAU + p * 2; const r = 0.7 + 0.7 * hash(i); mote.set(i, V(Math.cos(a) * r, 0.3 + p * 3.7, Math.sin(a) * r), 0.13, i % 3 ? 0xb58aff : 0xe8dcff, Math.sin(p * Math.PI) * 0.95) })
      mist.list.forEach((_, i) => { const p = ((t / L) + hash(i + 40)) % 1; const a = hash(i) * TAU + p; mist.set(i, V(Math.cos(a) * (0.8 + p * 0.7), 0.22 + p * 0.15, Math.sin(a) * (0.8 + p * 0.7)), 0.9 + p * 0.8, 0x7a4fd0, Math.sin(p * Math.PI) * 0.14) })
      trophy.userData.gem.emissiveIntensity = (look.gemGlow ?? 2) * (0.85 + 0.15 * Math.sin((t / L) * TAU * 3))
    }
  } else if (kind === 'endless') {
    // light running for ever round the loop, sparks falling into the black sun, embers off the
    // three lanterns
    const run = [0, 1].map(() => new Ribbon(fx, 60)), fall = P(T.star, up(44)), fire = P(T.flame, 18), tw = P(T.star, up(14))
    f = (t) => {
      const y0 = trophy.userData.topY + Math.sin((t / L) * TAU) * 0.02
      run.forEach((rb, b) => {
        for (let i = 0; i < rb.n; i++) { const u = i / (rb.n - 1); const a = ((t / L) + b / 2 + u * 0.24) * TAU; const d = 1 + Math.sin(a) ** 2; rb.set(i, V(1.32 * Math.cos(a) / d, y0 + 1.39 * Math.sin(a) * Math.cos(a) / d, 0.03 - Math.sin(a) * 0.13 + 0.13), 0.06 * u, u > 0.92 ? 0xffffff : 0xffb850, u * u * 0.6) }
        rb.update()
      })
      fall.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 20)) % 1; const a = hash(i + 30) * TAU + p * p * 3; const r = (1 - p) * (1.1 + 0.6 * hash(i)) + 0.22; fall.set(i, V(Math.cos(a) * r, y0 + Math.sin(a) * r * 0.9, 0.25 + 0.2 * hash(i + 4)), 0.15 * (1 - p) + 0.05, i % 3 ? 0xffc870 : 0x9fe0ff, Math.sin(p * Math.PI) * 0.9) })
      fire.list.forEach((_, i) => { const k = i % 3, p = ((t / (L / 3)) + hash(i)) % 1; const a = Math.PI / 2 + k * TAU / 3 + TAU / 6; fire.set(i, V(Math.cos(a) * 0.94 + (hash(i + 2) - 0.5) * 0.08, 0.6 + p * 0.36, Math.sin(a) * 0.94), 0.26 * (1 - p * 0.6), new THREE.Color().lerpColors(new THREE.Color(0xfff0b0), new THREE.Color(0xff6a10), p), (1 - p) * 0.4 * Math.min(1, p * 8)) })
      tw.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 60)) % 1; tw.set(i, V((hash(i + 61) - 0.5) * 2.6, 0.5 + hash(i + 62) * 3, (hash(i + 63) - 0.5) * 1.4), 0.22 * Math.sin(p * Math.PI), 0xfff2d0, Math.sin(p * Math.PI) * 0.8) })
    }
  } else if (kind === 'frost') {
    const flakes = P(T.flake, up(26)), mist = P(T.smoke, up(18)), tw = P(T.star, up(24))
    f = (t) => {
      flakes.list.forEach((_, i) => { const p = ((t / L) + hash(i)) % 1; const a = hash(i + 5) * TAU + (t / L) * TAU * (i % 2 ? 1 : -1); const r = 1.1 + 0.4 * hash(i + 8); flakes.set(i, V(Math.cos(a) * r, 3.8 - p * 3.4, Math.sin(a) * r), 0.22 + 0.12 * hash(i + 2), 0xd8f6ff, Math.sin(p * Math.PI) * 0.95, t * 1.2 + i) })
      mist.list.forEach((_, i) => { const p = ((t / L) + hash(i + 40)) % 1; const a = hash(i) * TAU + p * 1.5; mist.set(i, V(Math.cos(a) * (0.7 + p), 0.15 + p * 0.3, Math.sin(a) * (0.7 + p)), 0.9 + p, 0x8fd8ff, Math.sin(p * Math.PI) * 0.12) })
      tw.list.forEach((_, i) => { const p = ((t / L) * 3 + hash(i + 60)) % 1; const pos = V((hash(i + 61) - 0.5) * 1.6, 1.4 + hash(i + 62) * 2.2, (hash(i + 63) - 0.5) * 1.6); tw.set(i, pos, 0.3 * Math.sin(p * Math.PI), 0xffffff, Math.sin(p * Math.PI)) })
    }
  } else if (kind === 'storm') {
    const n = up(4)
    const SEG = 14, PER = 3
    const bolts = Array.from({ length: n }, () => [new Ribbon(fx, SEG * PER, { core: 0 }), new Ribbon(fx, SEG * PER, { core: 1 })])
    const sparks = P(T.star, up(36)), flash = P(T.glow, n)
    f = (t, frame) => {
      for (let b = 0; b < n; b++) {
        const slot = Math.floor(frame / 3)
        const on = hash(slot * 7 + b * 13) > 0.4
        const a1 = hash(slot + b * 5) * TAU
        const from = V(0, 3.05, 0), to = V(Math.cos(a1) * 1.45, 0.5 + hash(slot * 3 + b) * 1.4, Math.sin(a1) * 1.45)
        const pts = []
        for (let k = 0; k <= SEG; k++) { const u = k / SEG; const p = from.clone().lerp(to, u); if (k && k < SEG) { const j = Math.sin(u * Math.PI); p.x += (hash(slot * 31 + b * 17 + k) - 0.5) * 0.5 * j; p.y += (hash(slot * 37 + b * 11 + k) - 0.5) * 0.4 * j; p.z += (hash(slot * 41 + b * 7 + k) - 0.5) * 0.5 * j } pts.push(p) }
        const fade = on ? 1 - (frame % 3) * 0.25 : 0
        for (let k = 0; k < SEG; k++) for (let q = 0; q < PER; q++) { const i = k * PER + q, u = i / (SEG * PER - 1); const p = pts[k].clone().lerp(pts[k + 1], q / PER); bolts[b][0].set(i, p, 0.5, 0x3f8cff, 0.7 * fade * (1 - u * 0.4)); bolts[b][1].set(i, p, 0.11 * (1 - u * 0.5), 0xe8f4ff, 1.4 * fade) }
        for (const rb of bolts[b]) rb.update()
        flash.set(b, to, 0.8, 0x6fb8ff, 0.55 * fade)
      }
      sparks.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i)) % 1; const a = hash(i + 4) * TAU + p * TAU * 2; const r = 0.95 + 0.25 * Math.sin(p * TAU * 3 + i); sparks.set(i, V(Math.cos(a) * r, 1.0 + hash(i + 9) * 2.4 + Math.sin(p * TAU) * 0.2, Math.sin(a) * r), 0.2, i % 3 ? 0x9fd4ff : 0xffffff, Math.sin(p * Math.PI) * 1.2) })
    }
  } else if (kind === 'cosmic') {
    const rings = []
    for (let k = 0; k < up(2.4); k++) { const r = new THREE.Mesh(new THREE.TorusGeometry(1.15 + k * 0.18, 0.025, 8, 128), new THREE.MeshBasicMaterial({ color: k ? 0xff8ae0 : 0xa98bff, transparent: true, opacity: 0.9, blending: THREE.AdditiveBlending })); r.position.y = 2.0; fx.add(r); rings.push(r) }
    const nc = up(3), heads = P(T.star, nc), tails = Array.from({ length: nc }, () => new Ribbon(fx, 24)), dust = P(T.star, up(50)), neb = P(T.smoke, up(10))
    f = (t) => {
      rings.forEach((r, k) => { r.rotation.set(Math.PI / 2 + (k ? -0.5 : 0.45), (t / L) * TAU * (k ? -1 : 1), 0) })
      for (let c = 0; c < nc; c++) { for (let j = 0; j < 24; j++) { const a = (t / L) * TAU * (c % 2 ? -1 : 1) + c * TAU / nc - j * 0.04 * (c % 2 ? -1 : 1); const tilt = c % 2 ? -0.5 : 0.45; const ring = rings[c % rings.length] ?? rings[0]; const R = 1.15 + (c % 2) * 0.18; let p = V(Math.cos(a) * R, 0, Math.sin(a) * R); p.applyAxisAngle(V(1, 0, 0), tilt); p.y += 2.0; const u = j / 23; if (!j) heads.set(c, p, 0.3, 0xffffff, 1); tails[c].set(j, p, 0.16 * (1 - u * 0.7), u < 0.15 ? 0xffffff : 0xffb8f0, (1 - u) ** 1.5) } tails[c].update() }
      dust.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i)) % 1; dust.set(i, V((hash(i + 1) - 0.5) * 3, 0.6 + hash(i + 2) * 3.4, (hash(i + 3) - 0.5) * 3), 0.18 * Math.sin(p * Math.PI), i % 2 ? 0xffe6a0 : 0xd0a0ff, Math.sin(p * Math.PI)) })
      neb.list.forEach((_, i) => { const a = hash(i) * TAU + (t / L) * TAU * 0.5 * (i % 2 ? 1 : -1); neb.set(i, V(Math.cos(a) * 0.6, 2.1 + (hash(i + 3) - 0.5) * 1.2, Math.sin(a) * 0.6 - 0.9), 1.6, i % 2 ? 0x8a3cff : 0xff4ab0, 0.1, a) })
    }
  } else if (kind === 'toptown') {
    // a champion's parade: confetti tumbling down, two spotlights sweeping up behind, twinkles
    const conf = P(T.confetti, up(46), THREE.NormalBlending), beam = P(T.glow, up(2) * 16), tw = P(T.star, up(14))
    const CC = [0xffd24a, 0xfff0a0, 0x3a63ff, 0xffffff, 0xff5a8a]
    f = (t) => {
      conf.list.forEach((_, i) => { const p = ((t / L) + hash(i)) % 1; const x = (hash(i + 1) - 0.5) * 3.2 + Math.sin(p * TAU * 2 + i) * 0.15; const z = (hash(i + 2) - 0.5) * 1.6; conf.set(i, V(x, 4.6 - p * 4.4, z), 0.16, CC[i % CC.length], Math.min(1, (1 - p) * 4) * Math.min(1, p * 8), p * TAU * 3 * (i % 2 ? 1 : -1) + hash(i) * 6) })
      const nb = beam.list.length / 16
      for (let b = 0; b < nb; b++) { const sway = Math.sin((t / L) * TAU + b * Math.PI) * 0.45; const a = (b ? 1 : -1) * 0.35 + sway; for (let k = 0; k < 16; k++) { const u = k / 16; beam.set(b * 16 + k, V(Math.sin(a) * u * 3.6 + (b ? 0.5 : -0.5), 0.3 + Math.cos(a) * u * 3.8, -1.0), 0.3 + u * 0.9, 0x9fb8ff, 0.04 * (1 - u * 0.7)) } }
      tw.list.forEach((_, i) => { const p = ((t / L) * 2 + hash(i + 40)) % 1; tw.set(i, V((hash(i + 41) - 0.5) * 2.6, 0.6 + hash(i + 42) * 3.6, (hash(i + 43) - 0.5) * 1.8), 0.18 * Math.sin(p * Math.PI), i % 3 ? 0xfff0a0 : 0xffffff, Math.sin(p * Math.PI) * 0.8) })
      trophy.userData.gem.emissiveIntensity = (look.gemGlow ?? 1.6) * (0.85 + 0.15 * Math.sin((t / L) * TAU * 2))
    }
  } else {
    const wisp = P(T.flame, up(60)), runes = P(T.star, up(6)), shock = P(T.ring, 2)
    const tails = runes.list.map(() => new Ribbon(fx, 16))
    f = (t) => {
      wisp.list.forEach((_, i) => { const p = ((t / (L / 2)) + hash(i)) % 1; const a = hash(i + 3) * TAU + p * 2; const r = (0.5 + 0.5 * hash(i + 6)) * (1 - p * 0.5) + 0.3; wisp.set(i, V(Math.cos(a) * r, 0.3 + p * 3.6, Math.sin(a) * r), 0.7 * (1 - p * 0.6), new THREE.Color().lerpColors(new THREE.Color(0xd060ff), new THREE.Color(0x3a0080), p), (1 - p) * 0.35 * Math.min(1, p * 6)) })
      // each rune is a small star glint leading a soft comet tail along its orbit (no round blobs)
      runes.list.forEach((_, i) => {
        const a0 = (t / L) * TAU + i * TAU / runes.list.length, pos = (a) => V(Math.cos(a) * 1.25, 2.9 + Math.sin(a * 2) * 0.12, Math.sin(a) * 1.25)
        runes.set(i, pos(a0), 0.2, 0xf0c8ff, 1)
        const tl = tails[i]; for (let j = 0; j < 16; j++) { const u = j / 15; tl.set(j, pos(a0 - u * 0.9), 0.08 * (1 - u * 0.6), 0xd890ff, Math.pow(1 - u, 1.6) * 0.8) } tl.update()
      })
      for (let k = 0; k < 2; k++) { const p = ((t / (L / 2)) + k * 0.5) % 1; shock.list[k].material.rotation = 0; shock.set(k, V(0, 0.4, 0), 0.5 + p * 3.6, 0xb040ff, (1 - p) * 0.45) }
    }
  }
  // mythic only: a twin helix of the element's light spiralling up, a light pillar and a ground ring
  let myth = null
  if (tier >= 4) {
    // Each strand is one continuous ribbon of light (Kegan 2026-12-21: rows of glows still read as
    // dots), a brighter pulse flowing up it; a wide faint ribbon under it, a ground ring round the base.
    const HN = 120, helix = [0, 1].map(() => new Ribbon(fx, HN)), haze = [0, 1].map(() => new Ribbon(fx, 60, { core: 0 }))
    const pillar = new Sprites(fx, T.glow, 14), sweep = new Ribbon(fx, 96, { closed: true })
    const c2 = new THREE.Color(look.glow).lerp(new THREE.Color(0xffffff), 0.45)
    const at = (p, strand, t) => { const a = p * TAU * 2.5 + strand * Math.PI + (t / L) * TAU; const r = 1.35 - p * 0.5; return V(Math.cos(a) * r, 0.2 + p * 3.9, Math.sin(a) * r) }
    myth = (t) => {
      for (const strand of [0, 1]) {
        const h = helix[strand], z = haze[strand]
        for (let i = 0; i < HN; i++) {
          const p = i / (HN - 1), fade = Math.pow(Math.sin(p * Math.PI), 1.5)
          const flow = 0.7 + 0.3 * Math.sin((p * 2 - (t / L)) * TAU + strand * Math.PI)
          h.set(i, at(p, strand, t), 0.1 * (1 - p * 0.4), strand ? look.glow : c2, fade * flow * 0.95)
        }
        for (let i = 0; i < 60; i++) { const p = i / 59; z.set(i, at(p, strand, t), 0.55 * (1 - p * 0.4), look.glow, Math.sin(p * Math.PI) * 0.12) }
        h.update(); z.update()
      }
      pillar.list.forEach((_, i) => { const y = 0.3 + i * 0.35; pillar.set(i, V(0, y, -0.9), 1.4 - i * 0.05, look.glow, 0.06 * (0.8 + 0.2 * Math.sin((t / L) * TAU * 3 + i))) })
      for (let i = 0; i < 96; i++) { const a = i / 96 * TAU - (t / L) * TAU; sweep.set(i, V(Math.cos(a) * 1.15, 0.5, Math.sin(a) * 1.15), 0.09, c2, 0.75 + 0.25 * Math.sin(a * 3 + (t / L) * TAU * 3)) }
      sweep.update()
    }
  }
  // shared: halo behind, slow bob/spin of the topper, base glow ring for gold+
  return (t, frame) => {
    const pulse = 0.85 + 0.15 * Math.sin((t / L) * TAU * 2)
    halo.set(0, V(0, 2.2, -1.2), (2.2 + tier * 0.3) * pulse, look.glow, 0.035 + tier * 0.02)
    if (tier >= 3) { ring.set(0, V(0, 0.48, 0), 2.2 * pulse, look.glow, 0.22); ring.list[0].material.rotation = 0 } else ring.set(0, V(0, 0, 0), 0, 0, 0)
    // a skull never turns its back: it looks round instead of spinning
    const skull = look.topper === 'skull' || look.topper === 'hellskull' || look.topper === 'town' || look.topper === 'flag'
    if (top.userData.cloth) wave(top.userData.cloth, t)
    // (the skyline stays turned a little: square on, its flat fronts flare white in the bloom)
    top.rotation.y = look.topper === 'town' ? 0.75 + Math.sin((t / L) * TAU) * 0.1 : skull ? Math.sin((t / L) * TAU) * 0.45 : (t / L) * TAU * (tier >= 2 ? 1 : 0)
    top.position.y = (trophy.userData.topY ?? (look.topper === 'crown' ? 2.6 : 3.0)) + Math.sin((t / L) * TAU) * (tier >= 2 ? (trophy.userData.topY ? 0.02 : 0.07) : 0)
    if (tier >= 1 && f) f(t, frame)
    if (myth) myth(t)
  }
}

// ── stage ────────────────────────────────────────────────────────────────────
export function stage(canvas, w, h, { bloom = 0.9, bg = 0x0b1230 } = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true, alpha: bg === null })
  renderer.setSize(w, h, false); renderer.setPixelRatio(1)
  renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 0.9
  const scene = new THREE.Scene(); if (bg !== null) scene.background = new THREE.Color(bg)
  const pm = new THREE.PMREMGenerator(renderer); scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture; scene.environmentIntensity = 0.7
  const key = new THREE.DirectionalLight(0xffffff, 1.6); key.position.set(3, 6, 5); scene.add(key)
  const rim = new THREE.DirectionalLight(0x88aaff, 1.2); rim.position.set(-4, 3, -4); scene.add(rim)
  const camera = new THREE.PerspectiveCamera(30, w / h, 0.1, 100)
  const comp = new EffectComposer(renderer, new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: 4 })); comp.setSize(w, h)
  comp.addPass(new RenderPass(scene, camera))
  comp.addPass(new UnrealBloomPass(new THREE.Vector2(w, h), bloom, 0.4, 0.82))
  comp.addPass(new OutputPass())
  return { renderer, scene, camera, comp }
}
export { THREE }

// A trophy's look at a grade (1 Bronze, 2 Silver, 3 Gold, 4 Mythic): the lower grades are cast in
// their metal with dimmer gems; Mythic keeps the element's own.
const GRADE_METAL = { 1: 0xb8683a, 2: 0xd4dce8, 3: 0xffc23a }
export function lookFor(kind, grade) {
  const look = { ...LOOKS[kind] }
  if (grade < 4) {
    look.metal = GRADE_METAL[grade]
    look.rough = 0.24
    look.gemGlow = 0.6 + grade * 0.3
    if (grade === 1) look.enamel = 0x2a1a12
    if (grade === 2) look.enamel = 0x1e2433
  }
  return look
}
