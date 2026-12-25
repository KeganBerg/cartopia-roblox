import { CylinderGeometry, SphereGeometry, TorusGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, honey, interior, poly, vent, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, tube, plate, wellX, type V3 } from './kit'

// Nocturne: After Dark's last prize (Roblox only, shared/AfterDark), the Night Owls' leader Nova's
// own car, won off her in the boss race. A low, wide mid-engine coupe drawn round an owl: a short
// sharp nose with two big round amber "owl eye" lamps under swept brows and a beak-shaped chrome
// splitter between them, a bubble cabin pushed forward, chrome feather blades along each flank,
// a louvred engine cover, a swept rear wing shaped like an owl's spread wings on two
// stalks, a slim full-width tail lamp bar over a black diffuser with four fins, and twin centre
// pipes. Our own drawing; the name is invented.

export const NOCTURNE = { len: 1.44, wid: 0.86, wheel: 0.15 }

// The spread wings of the rear wing seen from above: a gull shape, half span s, chord c.
function wings(s: number, c: number): [number, number][] {
  const out: [number, number][] = []
  const n = 8
  for (let i = 0; i <= n; i++) {
    const t = i / n
    const x = -s + 2 * s * t
    const back = c * (0.55 + 0.45 * Math.abs(2 * t - 1))
    out.push([x, Math.abs(x) < s * 0.15 ? c * 0.35 : back])
  }
  for (let i = n; i >= 0; i--) {
    const t = i / n
    const x = -s + 2 * s * t
    out.push([x, -c * 0.05 * (1 - Math.abs(2 * t - 1))])
  }
  return out
}

export function nocturneGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = NOCTURNE.wheel
  const wz = NOCTURNE.len * 0.33
  const fz = 0.71
  const tz = -0.7

  // Body: a short low nose rising to fat front fenders, a pinched waist with the side intakes,
  // broad rear haunches round the engine, a high cut-off tail.
  const body = new Loft([
    bodyRing(fz, 0.33, 0.07, 0.15, 0.168, 0.18, 0.165, true),
    bodyRing(0.66, 0.39, 0.066, 0.17, 0.2, 0.2, 0.18, true),
    bodyRing(0.58, 0.43, 0.064, 0.22, 0.27, 0.22, 0.2, true),
    bodyRing(0.48, 0.44, 0.064, 0.24, 0.296, 0.23, 0.21, true),
    bodyRing(0.38, 0.436, 0.064, 0.236, 0.29, 0.23, 0.214, true),
    bodyRing(0.26, 0.42, 0.064, 0.2, 0.24, 0.23, 0.216, true),
    bodyRing(0.12, 0.41, 0.064, 0.186, 0.218, 0.23, 0.216, true),
    bodyRing(-0.04, 0.408, 0.064, 0.19, 0.224, 0.23, 0.22, true),
    bodyRing(-0.2, 0.426, 0.064, 0.21, 0.25, 0.24, 0.228, true),
    bodyRing(-0.34, 0.448, 0.066, 0.244, 0.294, 0.25, 0.236, true),
    bodyRing(-0.48, 0.456, 0.068, 0.256, 0.31, 0.25, 0.242, true),
    bodyRing(-0.6, 0.448, 0.074, 0.25, 0.3, 0.25, 0.246, true),
    bodyRing(tz, 0.42, 0.084, 0.226, 0.262, 0.25, 0.248, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A bubble cabin pushed forward: a steep wrap-round screen, a short roof, a quick drop onto the
  // engine cover.
  const glass = new Loft([
    glassRing(0.24, 0.28, 0.2, 0.24, 0.22, true),
    glassRing(0.16, 0.3, 0.205, 0.25, 0.29, true),
    glassRing(0.06, 0.31, 0.21, 0.25, 0.33, true),
    glassRing(-0.06, 0.31, 0.214, 0.245, 0.34, true),
    glassRing(-0.18, 0.305, 0.22, 0.235, 0.33, true),
    glassRing(-0.28, 0.29, 0.226, 0.21, 0.3, true),
    glassRing(-0.34, 0.27, 0.23, 0.18, 0.27, true),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [0.04, -0.24], pillar: [0.22, 0.04], belt: [0.24, -0.34], mirror: [0.18, 0.24, 0.3], roofPart: 'black' })
  interior(k, h, -0.12, 0.14)

  const R = 0.175
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // The owl's face: two big round amber eyes, each in a chrome ring with a dark pupil-like
  // projector, under a swept brow; a chrome beak splitter between them; black intakes below.
  const ey = 0.118
  const ez = fz
  for (const sd of SIDES) {
    const ex = sd * 0.16
    k.add('chrome', new TorusGeometry(0.038, 0.007, 8, 24), [ex, ey, ez + 0.004])
    k.add('amber', disc(0.036, 24), [ex, ey, ez + 0.005])
    k.add('black', disc(0.015, 18), [ex, ey + 0.002, ez + 0.008])
    k.add('lamp', new SphereGeometry(0.006, 8, 6), [ex - sd * 0.008, ey + 0.012, ez + 0.01])
    // An iris ring round the pupil and a white LED eyelid arcing over the top of each eye.
    k.add('chrome', new TorusGeometry(0.024, 0.0025, 6, 24), [ex, ey, ez + 0.007])
    const lid: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const a = Math.PI * (0.15 + 0.7 * (i / 8))
      lid.push([ex + Math.cos(a) * 0.046, ey + Math.sin(a) * 0.046, ez + 0.009])
    }
    tube(k, 'lamp', lid, 0.0045, 16, 6)
    // The brow: a swept blade over each eye, rising to the outside like an owl's ear tufts.
    beam(k, 'black', [sd * 0.1, ey + 0.044, ez + 0.006], [sd * 0.22, ey + 0.058, ez + 0.002], 0.008, 0.014)
    beam(k, 'chrome', [sd * 0.22, ey + 0.058, ez + 0.002], [sd * 0.28, ey + 0.074, ez - 0.03], 0.006, 0.012)
    // Intake under each eye.
    k.add('black', rbox(0.11, 0.032, 0.02, 0.01), [sd * 0.2, 0.072, fz - 0.012])
    honey(k, sd * 0.2, 0.072, fz - 0.001, 0.1, 0.026, 0.005, 1)
    // Two small canards on the nose's corner, ahead of the front wheel.
    for (let i = 0; i < 2; i++) beam(k, 'black', [sd * 0.27, 0.075 + i * 0.03, fz - 0.03 - i * 0.015], [sd * 0.33, 0.085 + i * 0.03, fz - 0.07 - i * 0.015], 0.004, 0.03)
  }
  k.add('chrome', poly([[-0.04, 0.03], [0, -0.05], [0.04, 0.03]]), [0, 0.1, fz + 0.006])
  k.add('black', poly([[-0.026, 0.022], [0, -0.03], [0.026, 0.022]]), [0, 0.1, fz + 0.007])
  // The crest on the nose above the beak: an owl's head in chrome, two violet eyes.
  k.add('chrome', new CylinderGeometry(0.019, 0.019, 0.004, 18), [0, 0.148, fz + 0.004], [Math.PI / 2, 0, 0])
  for (const sd of SIDES) {
    k.add('black', disc(0.006, 12), [sd * 0.008, 0.149, fz + 0.0065])
    k.add('chrome', poly([[-0.006, 0], [0.006, 0], [0, 0.012]]), [sd * 0.013, 0.162, fz + 0.004], [0, 0, sd * -0.3])
  }
  if (!fit.kit) {
    k.add('black', box(0.6, 0.01, 0.07), [0, 0.05, fz - 0.03])
    k.add('chrome', rbox(0.58, 0.006, 0.012, 0.003), [0, 0.056, fz + 0.002])
    // Splitter endplates and two black stakes under its lip.
    for (const sd of SIDES) {
      k.add('black', box(0.006, 0.03, 0.06), [sd * 0.3, 0.062, fz - 0.03])
      k.add('dark', box(0.006, 0.02, 0.006), [sd * 0.12, 0.04, fz - 0.02])
    }
  }

  // Hood: two shallow vents and a gloss black centre stripe up to the screen.
  if (!fit.hood) {
    for (const sd of SIDES) vent(S, sd * 0.12, 0.5, 0.075, 0.1, 5, sd * 0.08)
    const pts: V3[] = []
    for (let i = 0; i <= 8; i++) {
      const z = fz - 0.04 - i * ((fz - 0.28) / 8)
      pts.push([0, S.y(0, z) + 0.002, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'black', pts[i], pts[i + 1], 0.05, 0.003)
  }

  // Flanks: three chrome feather blades sweeping back from behind the front wheel; a big side intake
  // ahead of the rear wheel; chrome door handles.
  for (const sd of SIDES) {
    for (let i = 0; i < 3; i++) {
      const z0 = 0.24 - i * 0.05
      const z1 = z0 - (0.24 - i * 0.04)
      const y0 = 0.175 - i * 0.022
      const y1 = y0 - 0.01
      beam(k, 'chrome', [sd * (S.side(z0) + 0.003), y0, z0], [sd * (S.side(z1) + 0.003), y1, z1], 0.006, 0.012 - i * 0.002)
    }
    const iz = -wz + R + 0.06
    k.add('black', rbox(0.012, 0.07, 0.12, 0.012), [sd * (S.side(iz) - 0.002), 0.15, iz])
    for (let i = 0; i < 4; i++) k.add('dark', box(0.014, 0.004, 0.1), [sd * (S.side(iz) + 0.002), 0.125 + i * 0.016, iz])
    k.add('chrome', rbox(0.008, 0.01, 0.045, 0.004), [sd * (S.side(-0.06) + 0.004), 0.192, -0.06])
    // A black side skirt between the wheels with a chrome edge, and the door's shut lines.
    const sz0 = wz - R - 0.015, sz1 = -wz + R + 0.015
    beam(k, 'black', [sd * (S.side(sz0) - 0.004), 0.082, sz0], [sd * (S.side(sz1) - 0.004), 0.082, sz1], 0.03, 0.022)
    beam(k, 'chrome', [sd * (S.side(sz0) + 0.007), 0.07, sz0], [sd * (S.side(sz1) + 0.007), 0.07, sz1], 0.004, 0.004)
    for (const dz of [0.2, -0.17]) beam(k, 'dark', [sd * (S.side(dz) + 0.002), 0.1, dz], [sd * (S.side(dz) + 0.002), 0.21, dz - 0.01], 0.003, 0.003)
    // Fuel filler: a chrome cap on the rear haunch.
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.004, 16), [sd * (S.side(-0.5) + 0.001), 0.21, -0.5], [0, 0, Math.PI / 2])
    k.add('black', new TorusGeometry(0.018, 0.002, 4, 16), [sd * (S.side(-0.5) + 0.002), 0.21, -0.5], [0, Math.PI / 2, 0])
  }

  // Engine cover: louvres in rows behind the cabin, a raised gloss black spine.
  for (const sd of SIDES) vent(S, sd * 0.11, -0.48, 0.13, 0.22, 7)
  // Two roof scoops at the back of the roof like an owl's ear tufts, honeycomb in their mouths.
  for (const sd of SIDES) {
    const x = sd * 0.075
    k.add('paint', rbox(0.06, 0.034, 0.12, 0.012), [x, 0.33, -0.22], [0.12, 0, 0])
    k.add('black', rbox(0.048, 0.022, 0.006, 0.006), [x, 0.336, -0.158])
    honey(k, x, 0.336, -0.154, 0.044, 0.018, 0.004, 1)
  }
  beam(k, 'black', [0, S.y(0, -0.36) + 0.006, -0.36], [0, S.y(0, -0.62) + 0.006, -0.62], 0.024, 0.006)

  // The rear wing: an owl's spread wings, on two black stalks, with a feathered trailing edge.
  if (!fit.spoiler) {
    const wy = 0.33
    const wzz = tz + 0.06
    for (const sd of SIDES) {
      const x = sd * 0.14
      tube(k, 'black', [[x, S.y(0.14, wzz + 0.03), wzz + 0.03], [x, wy - 0.07, wzz + 0.01], [x, wy + 0.01, wzz + 0.04], [x, wy + 0.012, wzz + 0.07]], 0.008, 12, 6)
    }
    // A third brake lamp along the wing's middle.
    k.add('tail', box(0.12, 0.006, 0.006), [0, wy + 0.012, wzz + 0.03])
    // (A thin solid wing: the outline drawn top and bottom with an edge between.)
    k.add('paint', poly(wings(0.42, 0.11)), [0, wy + 0.006, wzz + 0.03], [-Math.PI / 2, 0, 0])
    k.add('black', poly(wings(0.42, 0.11).map(([x, y]) => [x, -y] as [number, number])), [0, wy, wzz + 0.03], [Math.PI / 2, 0, 0])
    k.add('chrome', box(0.84, 0.006, 0.01), [0, wy + 0.003, wzz + 0.03])
    for (const sd of SIDES) {
      // Endplates cut into three feathers.
      for (let i = 0; i < 3; i++) k.add('black', rbox(0.006, 0.018, 0.13 - i * 0.025, 0.004), [sd * 0.42, wy - i * 0.02, wzz - 0.02 - i * 0.012], [-0.1 * i, 0, 0])
    }
  }

  // Tail: a slim full-width lamp bar, two round lamps at its ends like eyes again, the plate, a
  // black diffuser with four fins and twin centre pipes.
  const ty = 0.2
  k.add('black', rbox(0.78, 0.04, 0.006, 0.01), [0, ty, tz - 0.002])
  k.add('tail', rbox(0.72, 0.012, 0.004, 0.004), [0, ty, tz - 0.006])
  for (const sd of SIDES) {
    k.add('chrome', new TorusGeometry(0.024, 0.005, 8, 20), [sd * 0.34, ty, tz - 0.006])
    k.add('tail', disc(0.022, 20), [sd * 0.34, ty, tz - 0.008], [0, Math.PI, 0])
  }
  // Feathered lamp segments fanning from the bar's ends, and a honeycomb panel below it.
  for (const sd of SIDES) for (let i = 0; i < 4; i++) {
    k.add('tail', box(0.03, 0.006, 0.004), [sd * (0.26 - i * 0.04), ty - 0.016 - i * 0.004, tz - 0.006], [0, 0, sd * 0.25])
  }
  honey(k, 0, 0.12, tz - 0.004, 0.5, 0.02, 0.005, -1)
  for (const sd of SIDES) k.add('black', rbox(0.08, 0.05, 0.006, 0.01), [sd * 0.33, 0.13, tz - 0.003])
  for (const sd of SIDES) for (let i = 0; i < 3; i++) k.add('dark', box(0.07, 0.004, 0.004), [sd * 0.33, 0.115 + i * 0.015, tz - 0.007])
  plate(k, 0.155, tz - 0.004)
  k.add('chrome', new CylinderGeometry(0.014, 0.014, 0.004, 16), [0, 0.236, tz + 0.004], [Math.PI / 2 + 0.4, 0, 0])
  if (!fit.kit) {
    // The diffuser: a black floor sweeping up out from under the tail, four fins hanging under it
    // with chrome tips, and a race car's rain lamp in its middle.
    const da = 0.35
    k.add('black', box(0.62, 0.008, 0.14), [0, 0.062, tz + 0.03], [-da, 0, 0])
    for (const dx of [-0.2, -0.07, 0.07, 0.2]) {
      k.add('dark', box(0.006, 0.028, 0.12), [dx, 0.05, tz + 0.01], [-da, 0, 0])
      k.add('chrome', box(0.007, 0.004, 0.02), [dx, 0.083, tz - 0.035])
    }
    k.add('tail', box(0.03, 0.012, 0.004), [0, 0.1, tz - 0.004])
  }
  if (!fit.exhaust) for (const sd of SIDES) {
    const x = sd * 0.035
    k.add('chrome', new CylinderGeometry(0.018, 0.018, 0.05, 14), [x, 0.1, tz - 0.014], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.013, 14), [x, 0.1, tz - 0.04], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
