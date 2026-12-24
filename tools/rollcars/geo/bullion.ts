import { CylinderGeometry, SphereGeometry } from 'three'
import type { Kit } from '../CarModel'
import { Loft } from '../loft'
import { Surface, bodyRing, box, disc, flatWell, glassRing, greenhouse, interior, poly, type ExoticFit, type ExoticHelpers } from '../exoticCars'
import { SIDES, rbox, beam, wellX, type V3 } from './kit'

// Bullion: the heists' prize (Roblox only), kept after twenty clean getaways. A broad armoured
// black-and-gold getaway coupe: a steel push bar across the nose with gold ingot
// over-riders, a wide gold-ringed grille with a gold B, riveted armour plates on the doors,
// a roof pod shaped like a gold bar, a vault-wheel
// fuel cap, wide hips, a squared tail with a gold bar across it and four pipes. Our own drawing;
// the name is invented.

export const BULLION = { len: 1.44, wid: 0.84, wheel: 0.16 }

export function bullionGeo(k: Kit, fit: ExoticFit, h: ExoticHelpers) {
  const r = BULLION.wheel
  const wz = BULLION.len * 0.33
  const fz = 0.72
  const tz = -0.7

  // Body: a blunt nose, a long flat bonnet, broad flanks and hips over the back wheels.
  const body = new Loft([
    bodyRing(fz, 0.38, 0.09, 0.2, 0.22, 0.22, 0.226),
    bodyRing(0.68, 0.41, 0.086, 0.226, 0.246, 0.236, 0.244),
    bodyRing(0.58, 0.42, 0.084, 0.236, 0.258, 0.244, 0.254),
    bodyRing(0.42, 0.42, 0.082, 0.24, 0.262, 0.248, 0.258),
    bodyRing(0.24, 0.418, 0.082, 0.242, 0.264, 0.248, 0.262),
    bodyRing(0.06, 0.414, 0.082, 0.244, 0.266, 0.248, 0.264),
    bodyRing(-0.12, 0.42, 0.082, 0.248, 0.27, 0.248, 0.266),
    bodyRing(-0.3, 0.44, 0.082, 0.254, 0.276, 0.248, 0.27),
    bodyRing(-0.46, 0.45, 0.084, 0.256, 0.278, 0.246, 0.272),
    bodyRing(-0.6, 0.44, 0.088, 0.254, 0.276, 0.24, 0.272),
    bodyRing(-0.66, 0.43, 0.092, 0.252, 0.274, 0.236, 0.272),
    bodyRing(tz, 0.41, 0.1, 0.25, 0.272, 0.226, 0.272, true),
  ], 5)
  k.add('paint', body.geometry({ capFront: true, capBack: true }))
  const S = new Surface(k, body, 5, 3)

  // A tall, upright cabin set back: a strong screen, a flat roof and a near-upright back window.
  const glass = new Loft([
    glassRing(0.16, 0.31, 0.266, 0.28, 0.28),
    glassRing(0.08, 0.32, 0.268, 0.272, 0.37),
    glassRing(-0.02, 0.322, 0.27, 0.268, 0.41),
    glassRing(-0.16, 0.322, 0.272, 0.266, 0.42),
    glassRing(-0.3, 0.32, 0.274, 0.262, 0.42),
    glassRing(-0.4, 0.316, 0.276, 0.256, 0.405),
    glassRing(-0.47, 0.3, 0.277, 0.246, 0.37),
    glassRing(-0.52, 0.28, 0.278, 0.23, 0.3),
  ], 5)
  k.add('glass', glass.geometry({ capFront: true, capBack: true }))
  greenhouse(k, h, glass, { roof: [-0.02, -0.4], pillar: [0.16, -0.02], belt: [0.16, -0.52], mirror: [0.12, 0.31, 0.27], roofPart: 'paint' })
  const roofY = (z: number) => glass.near(z).pts[4][1]
  interior(k, h, -0.2, 0.06)

  const R = 0.188
  for (const zz of [wz, -wz]) flatWell(k, S, zz, r - 0.004, R, r, wellX(S, zz, R))

  // Face: a wide black grille ringed in gold, vertical gold bars in it and a gold B badge;
  // square lamps either side in black bezels; amber running lights under them.
  const gy = 0.2
  k.add('amber', rbox(0.44, 0.11, 0.01, 0.02), [0, gy, fz + 0.002])
  k.add('black', rbox(0.41, 0.085, 0.012, 0.016), [0, gy, fz + 0.005])
  for (let i = 0; i < 9; i++) k.add('amber', box(0.008, 0.07, 0.006), [-0.16 + i * 0.04, gy, fz + 0.011])
  {
    const b: [number, number][] = [[-0.018, -0.022], [0.008, -0.022], [0.02, -0.012], [0.02, -0.003], [0.012, 0.002], [0.02, 0.008], [0.02, 0.016], [0.008, 0.024], [-0.018, 0.024]]
    k.add('amber', disc(0.05, 24), [0, gy + 0.002, fz + 0.014])
    k.add('black', disc(0.042, 24), [0, gy + 0.002, fz + 0.016])
    k.add('amber', poly(b.map(([x, y]) => [x * 1.5, y * 1.5] as [number, number])), [0, gy + 0.002, fz + 0.019])
  }
  for (const sd of SIDES) {
    k.add('black', rbox(0.1, 0.06, 0.01, 0.012), [sd * 0.31, 0.25, fz - 0.004])
    k.add('lamp', rbox(0.04, 0.04, 0.006, 0.008), [sd * 0.29, 0.25, fz + 0.002])
    k.add('lamp', rbox(0.04, 0.04, 0.006, 0.008), [sd * 0.335, 0.25, fz - 0.002])
    k.add('amber', box(0.08, 0.008, 0.004), [sd * 0.31, 0.21, fz + 0.002])
  }

  // A steel push bar across the nose with two gold ingot over-riders.
  if (!fit.kit) {
    const pz = fz + 0.05
    k.add('chrome', rbox(0.74, 0.04, 0.04, 0.012), [0, 0.11, pz])
    for (const sd of SIDES) {
      k.add('chrome', rbox(0.03, 0.04, 0.07, 0.008), [sd * 0.24, 0.11, fz + 0.02])
      k.add('amber', poly([[-0.035, -0.022], [0.035, -0.022], [0.026, 0.022], [-0.026, 0.022]]), [sd * 0.14, 0.11, pz + 0.021])
      k.add('amber', box(0.052, 0.006, 0.03), [sd * 0.14, 0.135, pz + 0.006])
    }
    for (let i = 0; i < 7; i++) k.add('black', new CylinderGeometry(0.005, 0.005, 0.004, 8), [-0.33 + i * 0.11, 0.11, pz + 0.021], [Math.PI / 2, 0, 0])
  }

  // Bonnet: two raised armour ribs with rivets, a gold line down the middle.
  if (!fit.hood) {
    for (const sd of SIDES) {
      const x = sd * 0.12
      for (let i = 0; i < 8; i++) {
        const z0 = 0.66 - i * 0.06, z1 = z0 - 0.06
        if (z1 < 0.17) break
        beam(k, 'dark', [x, S.y(Math.abs(x), z0) + 0.006, z0], [x, S.y(Math.abs(x), z1) + 0.006, z1], 0.022, 0.01)
        k.add('chrome', new SphereGeometry(0.004, 6, 4), [x, S.y(Math.abs(x), z0) + 0.012, z0])
      }
    }
    for (let i = 0; i < 8; i++) {
      const z0 = 0.68 - i * 0.06, z1 = z0 - 0.06
      if (z1 < 0.17) break
      beam(k, 'amber', [0, S.y(0, z0) + 0.002, z0], [0, S.y(0, z1) + 0.002, z1], 0.008, 0.002)
    }
  }

  // Flanks: riveted armour plates on the doors, a gold line along each shoulder, black sills,
  // riveted sills.
  for (const sd of SIDES) {
    for (const [z0, z1] of [[0.1, -0.12], [-0.14, -0.36]] as [number, number][]) {
      const zc = (z0 + z1) / 2, len = z0 - z1
      const x = sd * (S.side(zc) + 0.004)
      k.add('dark', box(0.006, 0.12, len), [x, 0.24, zc])
      for (const dy of [-0.05, 0.05]) for (let i = 0; i < 4; i++) {
        k.add('chrome', new SphereGeometry(0.004, 6, 4), [x + sd * 0.004, 0.24 + dy, z0 - 0.015 - i * ((len - 0.03) / 3)])
      }
    }
    const pts: V3[] = []
    for (let i = 0; i <= 14; i++) {
      const z = fz - 0.03 - i * ((fz - 0.03 - (tz + 0.03)) / 14)
      pts.push([sd * (S.side(z) + 0.003), S.wallTop(z) - 0.012, z])
    }
    for (let i = 0; i + 1 < pts.length; i++) beam(k, 'amber', pts[i], pts[i + 1], 0.004, 0.008)
    if (!fit.kit) k.add('black', rbox(0.026, 0.034, wz * 2 - R * 2 - 0.06, 0.006), [sd * (S.side(0) - 0.002), 0.08, 0])
  }

  // The roof pod: a gold bar on two black feet, with an amber light across its front.
  {
    const z = -0.18
    const y = roofY(z)
    for (const dz of [-0.07, 0.07]) k.add('black', rbox(0.2, 0.014, 0.024, 0.005), [0, y + 0.007, z + dz])
    k.add('amber', poly([[-0.13, -0.022], [0.13, -0.022], [0.11, 0.022], [-0.11, 0.022]]), [0, y + 0.034, z + 0.075])
    k.add('amber', poly([[-0.13, -0.022], [0.13, -0.022], [0.11, 0.022], [-0.11, 0.022]]), [0, y + 0.034, z - 0.075], [0, Math.PI, 0])
    k.add('amber', box(0.22, 0.004, 0.15), [0, y + 0.056, z])
    k.add('amber', box(0.26, 0.004, 0.15), [0, y + 0.012, z])
    k.add('lamp', box(0.16, 0.008, 0.004), [0, y + 0.034, z + 0.078])
  }

  // A vault-wheel fuel cap on the boot lid, right side: a steel disc with a gold three-spoke wheel.
  {
    const x = 0.17, z = -0.6
    const y = S.y(x, z)
    k.add('chrome', new CylinderGeometry(0.034, 0.034, 0.008, 20), [x, y + 0.004, z])
    for (let i = 0; i < 3; i++) k.add('amber', box(0.056, 0.006, 0.006), [x, y + 0.011, z], [0, i * Math.PI / 3, 0])
    k.add('amber', new SphereGeometry(0.009, 8, 6), [x, y + 0.012, z])
  }

  // Boot: a short lip spoiler in gold.
  if (!fit.spoiler) {
    const y0 = S.y(0, tz + 0.04)
    k.add('paint', rbox(0.66, 0.022, 0.05, 0.008), [0, y0 + 0.01, tz + 0.04], [-0.25, 0, 0])
    k.add('amber', box(0.64, 0.004, 0.004), [0, y0 + 0.022, tz + 0.016])
  }

  // Tail: square lamps, a gold bar across, the plate, a black diffuser and four pipes.
  const ty = 0.25
  k.add('black', rbox(0.7, 0.08, 0.008, 0.012), [0, ty, tz - 0.001])
  for (const sd of SIDES) {
    k.add('tail', rbox(0.1, 0.05, 0.004, 0.008), [sd * 0.27, ty, tz - 0.006])
    k.add('lamp', box(0.03, 0.02, 0.004), [sd * 0.17, ty - 0.012, tz - 0.006])
  }
  k.add('amber', poly([[-0.09, -0.014], [0.09, -0.014], [0.075, 0.014], [-0.075, 0.014]]), [0, ty + 0.008, tz - 0.006], [0, Math.PI, 0])
  k.add('chrome', rbox(0.11, 0.03, 0.004, 0.004), [0, 0.165, tz - 0.003])
  if (!fit.kit) {
    k.add('black', box(0.66, 0.04, 0.06), [0, 0.1, tz + 0.02])
    for (let i = 0; i < 5; i++) k.add('dark', box(0.006, 0.034, 0.03), [-0.1 + i * 0.05, 0.098, tz - 0.01])
  }
  if (!fit.exhaust) for (const sd of SIDES) for (const dx of [0, 0.055]) {
    const x = sd * (0.22 + dx)
    k.add('chrome', new CylinderGeometry(0.017, 0.017, 0.05, 14), [x, 0.1, tz - 0.012], [Math.PI / 2, 0, 0])
    k.add('black', disc(0.013, 14), [x, 0.1, tz - 0.038], [0, Math.PI, 0])
  }

  h.brakes(k, (z) => wellX(S, z, R) - 0.03, wz, r, 0.14)
}
