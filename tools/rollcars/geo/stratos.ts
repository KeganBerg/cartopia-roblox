import { CylinderGeometry, ExtrudeGeometry, Matrix4, Shape, SphereGeometry, TorusGeometry, Vector2, Vector3 } from 'three'
import type { Kit, Part } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, poly, spine, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, wellX, type V3 } from './kit'

// Stratos: the Sky Climb's prize (Roblox only), a hypercar for the one who reached the Summit. A
// long, low, pearl-white teardrop with a fighter's bubble canopy set well forward, gold pinlines
// running nose to tail, a gold crest down the nose and a jet's fin on the tail; from its haunches
// two great feathered wings sweep up and back, folded along its flanks, white feathers edged in
// gold; out of the tail two turbine nozzles glow sky blue. Our own drawing; the name is invented.

export const STRATOS = { len: 1.5, wid: 0.84, wheel: 0.15 }

const v3 = (p: V3) => new Vector3(p[0], p[1], p[2])

// A flat shape t thick, laid in the plane through `o` spanned by u (its x) and v (its y).
function plank(k: Kit, part: Part, pts: [number, number][], o: V3, u: V3, v: V3, t: number) {
  const g = new ExtrudeGeometry(new Shape(pts.map(([x, y]) => new Vector2(x, y))), { depth: t, bevelEnabled: false })
  g.translate(0, 0, -t / 2)
  const U = v3(u).normalize()
  const N = new Vector3().crossVectors(U, v3(v)).normalize()
  const V = new Vector3().crossVectors(N, U).normalize()
  g.applyMatrix4(new Matrix4().makeBasis(U, V, N))
  k.add(part, g, o)
}

export function stratosGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = STRATOS.wheel
  const wz = STRATOS.len * 0.33
  const fz = 0.74
  const tz = -0.74

  // Body: a long teardrop, a fine pointed nose, a waist pulled in behind the doors and smooth,
  // rounded haunches where the wings grow from.
  const body = new Loft([
    bodyRing(fz, 0.2, 0.084, 0.1, 0.112, 0.08, 0.118, true),
    bodyRing(0.69, 0.3, 0.078, 0.13, 0.15, 0.12, 0.14, true),
    bodyRing(0.6, 0.38, 0.072, 0.18, 0.21, 0.16, 0.16, true),
    bodyRing(0.49, 0.415, 0.07, 0.22, 0.25, 0.19, 0.178, true),
    bodyRing(0.36, 0.42, 0.07, 0.232, 0.262, 0.2, 0.192, true),
    bodyRing(0.22, 0.4, 0.07, 0.226, 0.254, 0.21, 0.212, true),
    bodyRing(0.06, 0.384, 0.07, 0.22, 0.246, 0.22, 0.232, true),
    bodyRing(-0.1, 0.392, 0.07, 0.232, 0.26, 0.232, 0.246, true),
    bodyRing(-0.26, 0.418, 0.07, 0.256, 0.288, 0.24, 0.258, true),
    bodyRing(-0.42, 0.43, 0.072, 0.266, 0.298, 0.236, 0.262, true),
    bodyRing(-0.56, 0.42, 0.076, 0.26, 0.29, 0.222, 0.258, true),
    bodyRing(-0.67, 0.38, 0.09, 0.244, 0.27, 0.2, 0.246, true),
    bodyRing(tz, 0.32, 0.104, 0.226, 0.25, 0.17, 0.232, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A fighter's bubble canopy, all glass, set forward, a gold frame down its middle and a gold hoop
  // across it behind the seats.
  const glass = new Loft([
    glassRing(0.32, 0.2, 0.198, 0.14, 0.215, true),
    glassRing(0.22, 0.28, 0.218, 0.22, 0.31, true),
    glassRing(0.1, 0.3, 0.234, 0.25, 0.37, true),
    glassRing(-0.02, 0.3, 0.244, 0.255, 0.39, true),
    glassRing(-0.14, 0.296, 0.252, 0.25, 0.385, true),
    glassRing(-0.26, 0.28, 0.258, 0.22, 0.35, true),
    glassRing(-0.36, 0.23, 0.262, 0.16, 0.31, true),
    glassRing(-0.44, 0.14, 0.266, 0.08, 0.28, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  const roofY = (z: number) => glass.near(z).pts[4][1]
  const frame: V3[] = []
  for (let i = 0; i <= 10; i++) {
    const z = 0.28 - i * 0.07
    frame.push([0, roofY(z) + 0.004, z])
  }
  tube(k, 'waffle', frame, 0.008, 24, 6)
  const hoop: V3[] = []
  for (let i = 0; i <= 10; i++) {
    const a = (i / 10) * Math.PI
    const p = glass.near(-0.2).pts
    hoop.push([Math.cos(a) * (p[2][0] + 0.004), p[1][1] + Math.sin(a) * (roofY(-0.2) - p[1][1] + 0.004), -0.2])
  }
  tube(k, 'waffle', hoop, 0.007, 20, 6)
  // The cockpit: two low seats and a slim dash, all inside the bubble.
  for (const sd of SIDES) h.seat(k, sd * 0.11, 0.15, -0.12, 0.13, 0.13)
  k.add('dash', rbox(0.38, 0.04, 0.08, 0.016), [0, 0.25, 0.18])
  h.steering(k, 0.11, 0.27, 0.11)

  const R = 0.176
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Gold pinlines: one along each flank from the nose to the tail, one up over each haunch.
  for (const sd of SIDES) {
    const line: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = 0.66 - i * 0.096
      const y = 0.17 + 0.02 * Math.sin(i * 0.45)
      line.push([sd * (S.side(z) + 0.003), y, z])
    }
    tube(k, 'waffle', line, 0.0045, 40, 5)
    if (!fit.kit) k.add('black', rbox(0.03, 0.022, 0.56, 0.008), [sd * (S.side(0) + 0.002), 0.088, 0])
  }

  // The crest: a gold blade down the middle of the nose, and a thin ridge on to the canopy.
  spine(k, 'waffle', fz - 0.03, 0.34, (z) => S.y(0, z), (z) => 0.006 + (0.7 - z) * 0.01, 0.012)

  // The wings: from each haunch a gold bone runs back along the deck, and from it a fan of nine
  // long white feathers, edged in gold, rises up and back, the longest at the tail end.
  if (!fit.spoiler) {
    for (const sd of SIDES) {
      const rz = -0.16
      const root: V3 = [sd * 0.25, S.y(0.25, rz) + 0.004, rz]
      // The wing's plane: U back along the bone (a little up and out), V up and out.
      const U = new Vector3(sd * 0.1, 0.16, -1).normalize()
      const hint = new Vector3(sd * 0.55, 1, 0)
      const V = hint.addScaledVector(U, -hint.dot(U)).normalize()
      const N = new Vector3().crossVectors(U, V).normalize().multiplyScalar(sd)
      const at = (a: number, b: number, n = 0): V3 => [root[0] + U.x * a + V.x * b + N.x * n, root[1] + U.y * a + V.y * b + N.y * n, root[2] + U.z * a + V.z * b + N.z * n]
      const bone: V3[] = [at(0, 0), at(0.1, 0.012), at(0.22, 0.02), at(0.34, 0.03), at(0.4, 0.05)]
      tube(k, 'waffle', bone, 0.012, 20, 8)
      k.add('waffle', new SphereGeometry(0.018, 10, 8), bone[0])
      const n = 9
      for (let i = 0; i < n; i++) {
        const t = i / (n - 1)
        const a0 = 0.03 + t * 0.34
        const ang = 0.3 + t * 0.85 // from V toward U
        const len = (0.17 + t * 0.2 - t * t * 0.04) * 1.15
        const w = 0.05 + t * 0.01
        const dir = new Vector3().addScaledVector(V, Math.cos(ang)).addScaledVector(U, Math.sin(ang)).normalize()
        const side = new Vector3().crossVectors(N, dir).normalize()
        const o = at(a0, 0.006, -0.012 + i * 0.006)
        const blade: [number, number][] = [[0, -w * 0.32], [len * 0.5, -w / 2], [len * 0.86, -w * 0.36], [len, -w * 0.06], [len * 0.97, w * 0.12], [len * 0.62, w / 2], [0, w * 0.32]]
        const edge: [number, number][] = blade.map(([x, y]) => [x * 1.05 - 0.004, y * 1.22])
        const d: V3 = [dir.x, dir.y, dir.z], sv: V3 = [side.x, side.y, side.z]
        plank(k, 'paint', blade, o, d, sv, 0.005)
        plank(k, 'waffle', edge, o, d, sv, 0.0025)
        // Its quill, in gold, on both faces.
        for (const f of [-1, 1]) {
          const q0: V3 = [o[0] + N.x * 0.003 * f, o[1] + N.y * 0.003 * f, o[2] + N.z * 0.003 * f]
          beam(k, 'waffle', q0, [q0[0] + dir.x * len * 0.8, q0[1] + dir.y * len * 0.8, q0[2] + dir.z * len * 0.8], 0.003, 0.0015)
        }
      }
      // Coverts: short rounded feathers lying along the bone over the roots of the fan.
      for (let i = 0; i < 5; i++) {
        const a0 = 0.02 + i * 0.075
        const dir = new Vector3().addScaledVector(V, 0.8).addScaledVector(U, 0.6).normalize()
        const side = new Vector3().crossVectors(N, dir).normalize()
        const c: [number, number][] = [[0, -0.024], [0.05, -0.03], [0.08, -0.016], [0.088, 0], [0.08, 0.016], [0.05, 0.03], [0, 0.024]]
        plank(k, 'paint', c, at(a0, 0.01, 0.046 + i * 0.002), [dir.x, dir.y, dir.z], [side.x, side.y, side.z], 0.005)
      }
      // Where it grows from: a gold collar on the haunch.
      k.add('waffle', new TorusGeometry(0.03, 0.007, 6, 18), [root[0], root[1] + 0.002, root[2]], [Math.PI / 2, 0, 0])
    }
  }

  // The tail fin: a jet's swept fin on the engine deck, white with a gold edge.
  {
    const fzc = -0.52
    const base = S.y(0, fzc)
    const fin: [number, number][] = [[0.12, 0], [-0.1, 0], [-0.16, 0.13], [-0.1, 0.14]]
    plank(k, 'paint', fin, [0, base - 0.004, fzc], [0, 0, 1], [0, 1, 0], 0.012)
    beam(k, 'waffle', [0, base + 0.002, fzc + 0.12], [0, base + 0.14, fzc - 0.1], 0.016, 0.006)
  }

  // Nose: two thin lamp blades sweeping back, a sky-blue intake under a gold lip.
  for (const sd of SIDES) {
    const blade: V3[] = []
    for (let i = 0; i <= 6; i++) {
      const t = i / 6
      const z = 0.68 - t * 0.12
      const x = sd * (0.1 + t * 0.2)
      blade.push([x, S.y(Math.abs(x), z) - 0.01 + t * 0.004, z + 0.004])
    }
    tube(k, 'lamp', blade, 0.006, 12, 6)
  }
  k.add('black', poly([[-0.14, 0.09], [0.14, 0.09], [0.12, 0.122], [-0.12, 0.122]]), [0, 0, fz + 0.002])
  k.add('display', box(0.2, 0.014, 0.004), [0, 0.106, fz + 0.001])
  k.add('waffle', box(0.26, 0.006, 0.01), [0, 0.126, fz])
  if (!fit.kit) k.add('black', box(0.5, 0.012, 0.06), [0, 0.078, fz - 0.02])

  // Tail: a pearl panel with a gold bar across, lamps in a thin red line, two turbine nozzles
  // glowing sky blue, and a finned diffuser.
  const ty = 0.2
  k.add('black', box(0.56, 0.05, 0.006), [0, ty, tz + 0.001])
  k.add('tail', box(0.5, 0.012, 0.006), [0, ty + 0.012, tz - 0.003])
  k.add('waffle', box(0.4, 0.006, 0.006), [0, ty - 0.014, tz - 0.003])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.15, tz - 0.002])
  if (!fit.exhaust) for (const x of [-0.16, 0.16]) {
    k.add('chrome', new CylinderGeometry(0.036, 0.04, 0.05, 20), [x, 0.12, tz - 0.004], [Math.PI / 2, 0, 0])
    k.add('waffle', new TorusGeometry(0.036, 0.005, 6, 24), [x, 0.12, tz - 0.03])
    k.add('display', disc(0.03, 20), [x, 0.12, tz - 0.0295], [0, Math.PI, 0])
    k.add('black', disc(0.012, 12), [x, 0.12, tz - 0.031], [0, Math.PI, 0])
    for (let b = 0; b < 6; b++) {
      const a = (b / 6) * Math.PI * 2
      k.add('chrome', box(0.003, 0.026, 0.004), [x + Math.cos(a) * 0.016, 0.12 + Math.sin(a) * 0.016, tz - 0.031], [0, 0, a])
    }
  }
  if (!fit.kit) {
    k.add('black', box(0.6, 0.026, 0.08), [0, 0.086, tz + 0.03])
    for (const x of [-0.06, 0, 0.06]) k.add('black', box(0.006, 0.04, 0.08), [x, 0.08, tz + 0.03])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.025, wz, r, 0.14)
}
