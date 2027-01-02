import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { box, disc, glassRing, plane, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, band, flankX, pipe, rbox, sheet, tube, type V3 } from './kit'
import { bend, chassis, horn, ring, through, vane } from './apex'

// Tarrock Fossil (Roblox only): a hunter of a hundred million years ago, half dug out of its rock.
// The nose is its skull, teeth round the mouth; its ribs hold the doors; its backbone runs over the
// roof and away in a tail. Our own drawing.

export const FOSSIL = { len: 1.56, wid: 0.88, wheel: 0.158 }
const BONE = 'cream' as const

export function fossilGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = FOSSIL.wheel, wz = FOSSIL.len * 0.33, fz = 0.76, tz = -0.76
  const { S, body, roofY } = chassis(k, h, {
    r, wz, lip: 'black',
    body: [
      ring(fz, 0.16, 0.13, 0.19, 0.21, 0.08, 0.222, true),
      ring(0.7, 0.28, 0.1, 0.214, 0.238, 0.13, 0.25, true),
      ring(0.6, 0.4, 0.084, 0.262, 0.292, 0.17, 0.274, true),
      ring(0.48, 0.436, 0.078, 0.288, 0.322, 0.2, 0.288, true),
      ring(0.32, 0.412, 0.078, 0.268, 0.3, 0.22, 0.3, true),
      ring(0.1, 0.37, 0.078, 0.254, 0.282, 0.24, 0.304, true),
      ring(-0.1, 0.366, 0.078, 0.258, 0.288, 0.25, 0.302, true),
      ring(-0.28, 0.4, 0.078, 0.28, 0.314, 0.26, 0.304, true),
      ring(-0.44, 0.444, 0.078, 0.304, 0.34, 0.26, 0.308, true),
      ring(-0.58, 0.434, 0.086, 0.298, 0.332, 0.23, 0.302, true),
      ring(-0.69, 0.36, 0.1, 0.262, 0.29, 0.18, 0.276, true),
      ring(tz, 0.25, 0.13, 0.222, 0.24, 0.12, 0.238, true),
    ],
    glass: [
      glassRing(0.24, 0.2, 0.284, 0.16, 0.3, true),
      glassRing(0.13, 0.262, 0.288, 0.2, 0.385, true),
      glassRing(0.01, 0.282, 0.292, 0.212, 0.436, true),
      glassRing(-0.13, 0.282, 0.296, 0.208, 0.444, true),
      glassRing(-0.28, 0.256, 0.3, 0.18, 0.412, true),
      glassRing(-0.42, 0.204, 0.302, 0.13, 0.354, true),
      glassRing(-0.5, 0.15, 0.302, 0.08, 0.318, true),
    ],
    roof: [0.1, -0.46], pillar: [0.22, 0.08], belt: [0.2, -0.47], mirror: [0.12, 0.3, 0.3], seat: [-0.1, 0.14],
  })
  const Y = (x: number, z: number) => S.y(Math.abs(x), z)

  // Rock: strata along the sides, each a thin proud ledge.
  for (const sd of SIDES) {
    for (let j = 0; j < 3; j++) {
      const y = 0.118 + j * 0.03
      tube(k, 'dark', Array.from({ length: 8 }, (_, i) => { const z = 0.3 - i * 0.085; return [sd * (flankX(body, z, y) + 0.001), y + 0.004 * Math.sin(i * 1.7 + j), z] as V3 }), 0.0045, 16, 5)
    }
  }

  // The skull: one cast of bone over the whole nose, eye holes burnt through it, ridged down the middle.
  if (!fit.hood) {
    const rows: [number, number][] = [[0.24, 0.1], [0.3, 0.17], [0.38, 0.245], [0.46, 0.275], [0.54, 0.27], [0.62, 0.235], [0.7, 0.17], [0.76, 0.115], [0.795, 0.07]]
    const up = (q: number, z: number) => 0.02 + 0.026 * Math.exp(-((q / 0.2) ** 2)) + 0.03 * Math.exp(-(((Math.abs(q) - 0.72) / 0.2) ** 2) - ((z - 0.5) / 0.12) ** 2)
    const Q = [-1, -0.86, -0.68, -0.48, -0.26, -0.1, 0, 0.1, 0.26, 0.48, 0.68, 0.86, 1]
    k.add(BONE, sheet(rows.map(([z, w]) => Q.map((q) => [q * w, (z > 0.755 ? 0.224 - (z - 0.755) * 0.55 : Y(q * w, z)) + (Math.abs(q) === 1 ? -0.006 : up(q, z)), z] as V3)), [0, 1, 0]))
    for (const sd of SIDES) {
      // Eye holes, with something still in them; the hole before the eye; nostrils.
      const ey = Y(0.17, 0.52) + 0.03
      k.add('black', new SphereGeometry(0.062, 22, 12), [sd * 0.168, ey, 0.535], [0.35, sd * 0.3, sd * -0.15], [1.05, 0.34, 1.1])
      k.add('amber', new SphereGeometry(0.019, 14, 8), [sd * 0.166, ey + 0.014, 0.55], [0.35, 0, 0], [1, 0.6, 1])
      k.add('black', new SphereGeometry(0.03, 14, 8), [sd * 0.112, Y(0.11, 0.645) + 0.022, 0.648], [0.25, sd * 0.25, 0], [0.62, 0.4, 1.35])
      k.add('black', new SphereGeometry(0.018, 12, 8), [sd * 0.034, 0.243, 0.765], [0.5, sd * 0.4, 0], [0.7, 0.5, 1.4])
      // Brow horns, and the cheekbone from the jaw hinge round the fender.
      horn(k, BONE, bend([sd * 0.2, Y(0.2, 0.44) + 0.03, 0.46], [sd * 0.24, 0.42, 0.45], [sd * 0.27, 0.455, 0.34]), (t) => 0.026 * (1 - t) + 0.001, 10, 8)
      horn(k, BONE, through([[sd * 0.1, 0.195, 0.785], [sd * 0.24, 0.205, 0.735], [sd * 0.36, 0.22, 0.64], [sd * 0.425, 0.25, 0.53]]), (t) => 0.021 - 0.006 * Math.abs(t - 0.4), 14, 8)
    }
  }
  for (const sd of SIDES) {
    // Lamps, out on the fenders: amber in a broken egg.
    k.add('black', new SphereGeometry(0.04, 18, 10), [sd * 0.312, 0.262, 0.628], [0.35, sd * 0.45, sd * -0.3], [1.15, 0.7, 1])
    k.add('lamp', new SphereGeometry(0.031, 16, 10), [sd * 0.316, 0.266, 0.639], [0.35, sd * 0.45, sd * -0.3], [1.1, 0.66, 0.95])
    // Teeth, top and bottom, longest at the front.
    for (let i = 0; i < 8; i++) {
      const t = i / 7, x = 0.03 + 0.3 * t, z = 0.805 - 0.17 * t ** 1.7, l = 0.05 * (1 - 0.45 * t) * (i % 2 ? 0.75 : 1)
      horn(k, 'salt', bend([sd * x, 0.19, z], [sd * x * 1.01, 0.165, z + 0.014], [sd * x, 0.188 - l, z + 0.002]), (q) => 0.0105 * (1 - q) + 0.0006, 6, 7)
      if (i < 7 && !fit.kit) horn(k, 'salt', bend([sd * (x + 0.02), 0.1, z - 0.004], [sd * (x + 0.02), 0.12, z + 0.012], [sd * (x + 0.02), 0.1 + l * 0.72, z]), (q) => 0.009 * (1 - q) + 0.0006, 6, 7)
    }
    if (!fit.kit) horn(k, BONE, through([[0, 0.088, 0.812], [sd * 0.14, 0.088, 0.79], [sd * 0.28, 0.092, 0.7], [sd * 0.37, 0.11, 0.6]]), () => 0.02, 14, 8)
    k.add('black', plane(0.3, 0.07), [sd * 0.15, 0.145, 0.757], [0, sd * 0.34, 0])

    // Ribs, sprung off the backbone's line, down round the doors.
    for (let i = 0; i < 6; i++) {
      const z = 0.25 - i * 0.092, low = 0.1 + 0.004 * i, x1 = flankX(body, z, 0.2), x2 = flankX(body, z, 0.13)
      horn(k, BONE, through([[sd * (x1 - 0.07), 0.292, z + 0.012], [sd * (x1 + 0.004), 0.262, z + 0.006], [sd * (x1 + 0.018), 0.2, z], [sd * (x2 + 0.014), 0.14, z + 0.012], [sd * (x2 - 0.004), low, z + 0.045]]), (t) => 0.0145 - 0.008 * t, 14, 8)
    }
    // A shoulder blade on the haunch, and a claw behind the front wheel.
    vane(k, BONE, bend([sd * 0.37, 0.335, -0.28], [sd * 0.43, 0.38, -0.42], [sd * 0.4, 0.33, -0.62]), [sd * 0.7, 0.3, 0], (t) => 0.02 + 0.045 * Math.sin(Math.PI * (0.15 + 0.7 * t)), 0.011, 10)
    for (let i = 0; i < 3; i++) horn(k, BONE, bend([sd * (0.37 + 0.012 * i), 0.085, 0.27 - i * 0.03], [sd * (0.44 + 0.01 * i), 0.1, 0.25 - i * 0.03], [sd * (0.455 + 0.006 * i), 0.066, 0.28 - i * 0.03]), (t) => 0.011 * (1 - t) + 0.001, 7, 7)
    // Ammonites set in the rock of the rear fender.
    const az = -0.66, ax = flankX(body, az, 0.2) + 0.004
    horn(k, 'brass', (t) => { const a = t * 15, R = 0.004 + 0.034 * t; return [sd * (ax + 0.002 * (1 - t)), 0.2 + Math.cos(a) * R, az + Math.sin(a) * R] }, (t) => 0.0025 + 0.0085 * t, 60, 7)
    // Lamps behind: coals between the bones.
    k.add('black', new SphereGeometry(0.04, 16, 8), [sd * 0.2, 0.2, tz - 0.0], [0, 0, 0], [1.5, 0.8, 0.5])
    k.add('tail', new SphereGeometry(0.026, 14, 8), [sd * 0.2, 0.2, tz - 0.012], [0, 0, 0], [1.6, 0.7, 0.5])
    horn(k, BONE, bend([sd * 0.1, 0.235, tz - 0.01], [sd * 0.2, 0.25, tz - 0.022], [sd * 0.3, 0.215, tz + 0.035]), (t) => 0.013 * (1 - 0.4 * t), 9, 7)
    if (!fit.exhaust) { pipe(k, sd * 0.13, 0.12, tz - 0.01, 0.024, 0.07); horn(k, BONE, (t) => { const a = t * Math.PI * 2; return [sd * 0.13 + Math.cos(a) * 0.029, 0.12 + Math.sin(a) * 0.029, tz - 0.036] }, () => 0.006, 18, 6) }
    band(k, S, 'stripe', sd * 0.34, 0.025, 0.5, 0.3, 5, 0.004)
  }

  // The backbone: a vertebra every hand's width from the scuttle over the roof to the tail, each with its spine.
  const knob = (p: V3, s: number, tilt: number, spine: number) => {
    k.add(BONE, new CylinderGeometry(0.021 * s, 0.021 * s, 0.03 * s, 10), p, [Math.PI / 2 + tilt, 0, 0])
    for (const sd of SIDES) horn(k, BONE, bend(p, [p[0] + sd * 0.03 * s, p[1] + 0.012 * s, p[2]], [p[0] + sd * 0.052 * s, p[1] + 0.002, p[2] - 0.02 * s]), (t) => 0.0085 * s * (1 - 0.7 * t), 5, 6)
    vane(k, BONE, bend(p, [p[0], p[1] + spine * 0.7, p[2] - 0.004], [p[0], p[1] + spine, p[2] - spine * 0.5]), [0, 0, 1], (t) => 0.014 * s * (1 - 0.5 * t), 0.0065 * s, 6)
  }
  for (let i = 0; i < 12; i++) { const z = 0.1 - i * 0.047; knob([0, roofY(z) + 0.01, z], 0.95, Math.atan2(roofY(z + 0.02) - roofY(z - 0.02), 0.04) * -1, 0.05 + 0.055 * Math.sin((i / 11) * Math.PI)) }
  if (!fit.spoiler) {
    // (The tail stands free of the car, up and back, smaller and smaller.)
    const go = through([[0, 0.318, -0.47], [0, 0.33, -0.6], [0, 0.39, -0.74], [0, 0.47, -0.87], [0, 0.5, -1.0], [0, 0.47, -1.1]])
    for (let i = 0; i < 14; i++) { const t = i / 13, p = go(t), q = go(Math.min(1, t + 0.02)), o = go(Math.max(0, t - 0.02)); knob(p, 1.02 - 0.62 * t, Math.atan2(q[1] - o[1], -(q[2] - o[2])), 0.055 * (1 - 0.75 * t)) }
    horn(k, BONE, go, (t) => 0.0115 * (1 - 0.8 * t), 30, 7)
  } else for (let i = 0; i < 4; i++) { const z = -0.5 - i * 0.05; knob([0, Y(0, z) + 0.01, z], 0.85, 0.1, 0.03) }

  k.add('black', poly([[0.22, 0.14], [-0.22, 0.14], [-0.24, 0.19], [0.24, 0.19]]), [0, 0, tz - 0.0015], [0, Math.PI, 0])
  k.add('chrome', plane(0.12, 0.03), [0, 0.165, tz - 0.004], [0, Math.PI, 0])
  if (!fit.kit) { k.add('black', box(0.5, 0.03, 0.16), [0, 0.11, -0.68]); for (const x of [-0.18, -0.06, 0.06, 0.18]) horn(k, BONE, bend([x, 0.13, tz + 0.03], [x, 0.09, tz - 0.03], [x, 0.07, tz + 0.03]), (t) => 0.009 * (1 - 0.6 * t), 7, 6) }
  void disc
}
